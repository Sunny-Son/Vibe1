import { LightningElement, wire, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getGuestCheckIns from '@salesforce/apex/GuestCheckInController.getGuestCheckIns';
import checkOutGuest from '@salesforce/apex/GuestCheckInController.checkOutGuest';

const STATUS_CHECKED_IN = 'Checked In';
const STATUS_CHECKED_OUT = 'Checked Out';
const FILTER_ALL = 'all';
const FILTER_OTHER = 'other';

const DATE_FORMAT_OPTIONS = {
    month: 'short',
    day: 'numeric',
    hour: '2-digit',
    minute: '2-digit'
};

export default class GuestCheckInDashboard extends NavigationMixin(LightningElement) {

    @track activeFilter = FILTER_ALL;
    @track isFormOpen = false;
    @track isSubmitting = false;

    // Set of record Ids currently mid-checkout (for per-row disabled state)
    _checkingOutIds = new Set();

    _wiredResult;
    records = [];
    isLoading = true;
    errorMessage = null;

    @wire(getGuestCheckIns)
    wiredCheckIns(result) {
        this._wiredResult = result;
        this.isLoading = false;
        if (result.data) {
            this.records = this._mapRecords(result.data);
            this.errorMessage = null;
        } else if (result.error) {
            this.errorMessage = result.error?.body?.message ?? 'Failed to load guest records.';
            this.records = [];
        }
    }

    // ─── Computed getters ────────────────────────────────────────────────────

    get filteredRecords() {
        if (this.activeFilter === FILTER_ALL) {
            return this.records;
        }
        if (this.activeFilter === FILTER_OTHER) {
            return this.records.filter(
                r => r.status !== STATUS_CHECKED_IN && r.status !== STATUS_CHECKED_OUT
            );
        }
        return this.records.filter(r => r.status === this.activeFilter);
    }

    get checkedInCount() {
        return this.records.filter(r => r.status === STATUS_CHECKED_IN).length;
    }

    get totalCount() {
        return this.records.length;
    }

    get hasError() {
        return !this.isLoading && !!this.errorMessage;
    }

    get isEmpty() {
        return !this.isLoading && !this.errorMessage && this.filteredRecords.length === 0;
    }

    get formToggleLabel() {
        return this.isFormOpen ? 'Cancel Check-In' : 'Check In Guest';
    }

    get formToggleIcon() {
        return this.isFormOpen ? 'utility:close' : 'utility:add';
    }

    get formToggleVariant() {
        return this.isFormOpen ? 'neutral' : 'brand';
    }

    get submitLabel() {
        return this.isSubmitting ? 'Saving...' : 'Check In';
    }

    // ─── Event handlers — form ───────────────────────────────────────────────

    handleFilterChange(event) {
        this.activeFilter = event.target.value;
    }

    handleToggleForm() {
        this.isFormOpen = !this.isFormOpen;
        this.isSubmitting = false;
    }

    handleFormSubmit() {
        this.isSubmitting = true;
    }

    async handleFormSuccess(event) {
        const newRecordId = event.detail.id;
        this.isSubmitting = false;
        this.isFormOpen = false;

        this.dispatchEvent(new ShowToastEvent({
            title: 'Guest Checked In',
            message: 'The guest has been checked in successfully.',
            variant: 'success'
        }));

        await refreshApex(this._wiredResult);

        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: newRecordId,
                objectApiName: 'Guest_Check_In__c',
                actionName: 'view'
            }
        });
    }

    handleFormError(event) {
        this.isSubmitting = false;
        const message = event.detail?.detail ?? event.detail?.message ?? 'An error occurred while saving.';
        this.dispatchEvent(new ShowToastEvent({
            title: 'Check-In Failed',
            message,
            variant: 'error',
            mode: 'sticky'
        }));
    }

    // ─── Event handlers — table ──────────────────────────────────────────────

    handleRowClick(event) {
        event.stopPropagation();
        const recordId = event.currentTarget.dataset.id;
        if (!recordId) return;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId,
                objectApiName: 'Guest_Check_In__c',
                actionName: 'view'
            }
        });
    }

    // Prevent row click navigation when clicking inside the action cell
    handleActionCellClick(event) {
        event.stopPropagation();
    }

    async handleCheckOut(event) {
        event.stopPropagation();
        const recordId = event.currentTarget.dataset.id;
        if (!recordId || this._checkingOutIds.has(recordId)) return;

        this._checkingOutIds = new Set([...this._checkingOutIds, recordId]);
        this._refreshRowState();

        try {
            await checkOutGuest({ recordId });
            this.dispatchEvent(new ShowToastEvent({
                title: 'Guest Checked Out',
                message: 'Check-out time recorded.',
                variant: 'success'
            }));
            await refreshApex(this._wiredResult);
        } catch (error) {
            const message = error?.body?.message ?? 'Failed to check out guest.';
            this.dispatchEvent(new ShowToastEvent({
                title: 'Check-Out Failed',
                message,
                variant: 'error',
                mode: 'sticky'
            }));
        } finally {
            this._checkingOutIds = new Set([...this._checkingOutIds].filter(id => id !== recordId));
            this._refreshRowState();
        }
    }

    async handleRefresh() {
        this.isLoading = true;
        try {
            await refreshApex(this._wiredResult);
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Refresh Failed',
                message: error?.body?.message ?? 'Could not refresh guest data.',
                variant: 'error'
            }));
        } finally {
            this.isLoading = false;
        }
    }

    // ─── Private helpers ─────────────────────────────────────────────────────

    _refreshRowState() {
        // Re-derive rows to pick up changed isCheckingOut values
        if (this._lastRawRecords) {
            this.records = this._mapRecords(this._lastRawRecords);
        }
    }

    _mapRecords(rawRecords) {
        this._lastRawRecords = rawRecords;
        return rawRecords.map(r => {
            const isCheckedIn = r.Status__c === STATUS_CHECKED_IN;
            const isCheckingOut = this._checkingOutIds.has(r.Id);
            return {
                id: r.Id,
                name: r.Name,
                hostName: r.Host__r?.Name ?? '—',
                company: r.Company__c ?? '—',
                purpose: r.Purpose_of_Visit__c ?? '—',
                status: r.Status__c ?? '—',
                badgeNumber: r.Badge_Number__c ?? '—',
                checkInFormatted: this._formatDateTime(r.Check_In_Time__c),
                checkOutFormatted: this._formatDateTime(r.Check_Out_Time__c),
                isCheckedIn,
                isCheckingOut,
                checkOutLabel: isCheckingOut ? 'Checking out...' : 'Check Out',
                rowClass: isCheckedIn ? 'guest-row guest-row_active' : 'guest-row',
                badgeClass: this._badgeClass(r.Status__c)
            };
        });
    }

    _formatDateTime(isoString) {
        if (!isoString) return '—';
        return new Date(isoString).toLocaleString(undefined, DATE_FORMAT_OPTIONS);
    }

    _badgeClass(status) {
        switch (status) {
            case STATUS_CHECKED_IN:  return 'badge-checked-in';
            case STATUS_CHECKED_OUT: return 'badge-checked-out';
            case 'No Show':          return 'badge-no-show';
            case 'Cancelled':        return 'badge-cancelled';
            default:                 return '';
        }
    }
}
