import { LightningElement, api } from 'lwc';

export default class GenericPageHeader extends LightningElement {
    @api title = '';
    @api subtitle = '';
    @api iconName = '';
    @api hasActions = false;
}
