Id hostId = '005oB000001fhwTQAQ';
DateTime now = DateTime.now();

List<SObject> records = new List<SObject>();

SObject r1 = (SObject) Type.forName('Guest_Check_In__c').newInstance();
r1.put('Host__c', hostId);
r1.put('Check_In_Time__c', now.addHours(-5));
r1.put('Check_Out_Time__c', now.addHours(-3));
r1.put('Purpose_of_Visit__c', 'Meeting');
r1.put('Status__c', 'Checked Out');
r1.put('Company__c', 'Acme Corp');
r1.put('Phone__c', '+14155550101');
r1.put('Badge_Number__c', 'B-001');
r1.put('Notes__c', 'Q2 partnership review with sales team.');
records.add(r1);

SObject r2 = (SObject) Type.forName('Guest_Check_In__c').newInstance();
r2.put('Host__c', hostId);
r2.put('Check_In_Time__c', now.addHours(-4));
r2.put('Check_Out_Time__c', now.addHours(-2));
r2.put('Purpose_of_Visit__c', 'Interview');
r2.put('Status__c', 'Checked Out');
r2.put('Company__c', 'Candidate');
r2.put('Phone__c', '+16505550192');
r2.put('Badge_Number__c', 'B-002');
r2.put('Notes__c', 'Senior Engineer interview — escorted to Room 3B.');
records.add(r2);

SObject r3 = (SObject) Type.forName('Guest_Check_In__c').newInstance();
r3.put('Host__c', hostId);
r3.put('Check_In_Time__c', now.addHours(-2));
r3.put('Purpose_of_Visit__c', 'Meeting');
r3.put('Status__c', 'Checked In');
r3.put('Company__c', 'Globex Solutions');
r3.put('Phone__c', '+12125550143');
r3.put('Badge_Number__c', 'B-003');
r3.put('Notes__c', 'NDA on file. Access to 4th floor only.');
records.add(r3);

SObject r4 = (SObject) Type.forName('Guest_Check_In__c').newInstance();
r4.put('Host__c', hostId);
r4.put('Check_In_Time__c', now.addHours(-1));
r4.put('Purpose_of_Visit__c', 'Delivery');
r4.put('Status__c', 'Checked In');
r4.put('Company__c', 'FastShip Logistics');
r4.put('Phone__c', '+14085550177');
r4.put('Badge_Number__c', 'B-004');
r4.put('Notes__c', 'IT equipment delivery — receiving dock, no escort needed.');
records.add(r4);

SObject r5 = (SObject) Type.forName('Guest_Check_In__c').newInstance();
r5.put('Host__c', hostId);
r5.put('Check_In_Time__c', now.addHours(-6));
r5.put('Check_Out_Time__c', now.addHours(-5).addMinutes(-30));
r5.put('Purpose_of_Visit__c', 'Interview');
r5.put('Status__c', 'Checked Out');
r5.put('Company__c', 'Candidate');
r5.put('Phone__c', '+15105550188');
r5.put('Badge_Number__c', 'B-005');
r5.put('Notes__c', 'Product Manager interview — panel in boardroom.');
records.add(r5);

SObject r6 = (SObject) Type.forName('Guest_Check_In__c').newInstance();
r6.put('Host__c', hostId);
r6.put('Check_In_Time__c', now.addDays(-1).addHours(-3));
r6.put('Check_Out_Time__c', now.addDays(-1).addHours(-1));
r6.put('Purpose_of_Visit__c', 'Meeting');
r6.put('Status__c', 'Checked Out');
r6.put('Company__c', 'Initech Partners');
r6.put('Phone__c', '+13035550155');
r6.put('Badge_Number__c', 'B-006');
r6.put('Notes__c', 'Contract renewal discussion. Parking validation provided.');
records.add(r6);

SObject r7 = (SObject) Type.forName('Guest_Check_In__c').newInstance();
r7.put('Host__c', hostId);
r7.put('Check_In_Time__c', now.addDays(-1).addHours(-2));
r7.put('Purpose_of_Visit__c', 'Delivery');
r7.put('Status__c', 'No Show');
r7.put('Company__c', 'Office Supplies Co');
r7.put('Phone__c', '+17205550166');
r7.put('Notes__c', 'Scheduled delivery did not arrive. Follow up required.');
records.add(r7);

SObject r8 = (SObject) Type.forName('Guest_Check_In__c').newInstance();
r8.put('Host__c', hostId);
r8.put('Check_In_Time__c', now.addDays(-2).addHours(-4));
r8.put('Check_Out_Time__c', now.addDays(-2).addHours(-2));
r8.put('Purpose_of_Visit__c', 'Event');
r8.put('Status__c', 'Checked Out');
r8.put('Company__c', 'TechConnect Community');
r8.put('Phone__c', '+14155550199');
r8.put('Badge_Number__c', 'B-007');
r8.put('Notes__c', 'Lunch & Learn speaker. VIP access to all floors.');
records.add(r8);

SObject r9 = (SObject) Type.forName('Guest_Check_In__c').newInstance();
r9.put('Host__c', hostId);
r9.put('Check_In_Time__c', now.addMinutes(-45));
r9.put('Purpose_of_Visit__c', 'Interview');
r9.put('Status__c', 'Checked In');
r9.put('Company__c', 'Candidate');
r9.put('Phone__c', '+19255550122');
r9.put('Badge_Number__c', 'B-008');
r9.put('Notes__c', 'UX Designer — currently in design studio with hiring team.');
records.add(r9);

SObject r10 = (SObject) Type.forName('Guest_Check_In__c').newInstance();
r10.put('Host__c', hostId);
r10.put('Check_In_Time__c', now.addDays(-1).addHours(-5));
r10.put('Check_Out_Time__c', now.addDays(-1).addHours(-4).addMinutes(-15));
r10.put('Purpose_of_Visit__c', 'Meeting');
r10.put('Status__c', 'Cancelled');
r10.put('Company__c', 'Pinnacle Ventures');
r10.put('Phone__c', '+16465550134');
r10.put('Notes__c', 'Guest cancelled 10 minutes before arrival. Record kept for audit.');
records.add(r10);

insert records;
System.debug('Inserted ' + records.size() + ' Guest_Check_In__c records successfully.');
