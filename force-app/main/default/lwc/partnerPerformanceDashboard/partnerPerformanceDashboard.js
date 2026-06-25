import { LightningElement, wire, track } from 'lwc';
import getPartnerMetrics from '@salesforce/apex/PartnerPerformanceService.getPartnerMetrics';

const COLUMNS = [
    { label: 'Rank',    fieldName: 'rank',        type: 'number',   initialWidth: 70,  sortable: false },
    {
        label: 'Partner', fieldName: 'accountUrl', type: 'url',
        typeAttributes: { label: { fieldName: 'partnerName' }, target: '_self' },
        initialWidth: 220, sortable: true, sortFieldName: 'partnerName'
    },
    { label: 'Tier',     fieldName: 'tier',        type: 'text',                        sortable: true  },
    { label: 'Leads',    fieldName: 'leadCount',   type: 'number',                      sortable: true  },
    { label: 'Opps',     fieldName: 'oppCount',    type: 'number',                      sortable: true  },
    { label: 'Won',      fieldName: 'wonCount',    type: 'number',                      sortable: true  },
    {
        label: 'Revenue', fieldName: 'revenue', type: 'currency',
        typeAttributes: { currencyCode: 'USD', minimumFractionDigits: 0, maximumFractionDigits: 0 },
        sortable: true
    },
    {
        label: 'Win Rate', fieldName: 'winRate', type: 'percent',
        typeAttributes: { minimumFractionDigits: 1, maximumFractionDigits: 1 },
        sortable: true
    }
];

export default class PartnerPerformanceDashboard extends LightningElement {

    @track columns = COLUMNS;
    @track rows    = [];

    sortedBy        = 'rank';
    sortedDirection = 'asc';
    isLoading       = true;
    errorMessage    = null;

    _rawMetrics = [];

    // ─── Wire ─────────────────────────────────────────────────────────────────

    @wire(getPartnerMetrics)
    wiredMetrics({ data, error }) {
        this.isLoading = false;
        if (data) {
            this._rawMetrics = data;
            this.rows = this._buildRows(data);
            this.errorMessage = null;
        } else if (error) {
            this.errorMessage = error?.body?.message ?? 'Failed to load partner metrics.';
            this._rawMetrics = [];
            this.rows = [];
        }
    }

    // ─── Computed getters ─────────────────────────────────────────────────────

    get hasError() {
        return !this.isLoading && !!this.errorMessage;
    }

    get isEmpty() {
        return !this.isLoading && !this.errorMessage && this.rows.length === 0;
    }

    get totalPartners() {
        return this._rawMetrics.length;
    }

    get totalLeads() {
        return this._rawMetrics.reduce((sum, m) => sum + (m.leadCount ?? 0), 0);
    }

    get totalWonDeals() {
        return this._rawMetrics.reduce((sum, m) => sum + (m.wonCount ?? 0), 0);
    }

    get totalRevenueFormatted() {
        const total = this._rawMetrics.reduce((sum, m) => sum + (m.revenue ?? 0), 0);
        return new Intl.NumberFormat('en-US', {
            style: 'currency',
            currency: 'USD',
            minimumFractionDigits: 0,
            maximumFractionDigits: 0
        }).format(total);
    }

    // ─── Sort handler ─────────────────────────────────────────────────────────

    handleSort(event) {
        const { fieldName, sortDirection } = event.detail;
        this.sortedBy        = fieldName;
        this.sortedDirection = sortDirection;
        this.rows = this._sortRows([...this.rows], fieldName, sortDirection);
    }

    // ─── Private helpers ──────────────────────────────────────────────────────

    _buildRows(metrics) {
        return metrics.map(m => ({
            ...m,
            accountUrl: `/lightning/r/Account/${m.accountId}/view`,
            // winRate from Apex is already a percentage value (e.g. 50.0)
            // lightning-datatable percent type expects a decimal fraction (0–1)
            winRate: m.winRate != null ? m.winRate / 100 : 0
        }));
    }

    _sortRows(rows, fieldName, direction) {
        const multiplier = direction === 'asc' ? 1 : -1;
        // When sorting the Partner url column, sort by partnerName text
        const resolvedField = fieldName === 'accountUrl' ? 'partnerName' : fieldName;

        return rows.sort((a, b) => {
            const aVal = a[resolvedField] ?? '';
            const bVal = b[resolvedField] ?? '';
            if (aVal < bVal) return -1 * multiplier;
            if (aVal > bVal) return  1 * multiplier;
            return 0;
        });
    }
}
