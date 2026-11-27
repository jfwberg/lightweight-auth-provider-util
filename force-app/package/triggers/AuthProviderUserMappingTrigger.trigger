trigger AuthProviderUserMappingTrigger on Auth_Provider_User_Mapping__c (before insert, before update) {
	
	// Keep private mappings visible to the Salesforce user they belong to.
	for(Auth_Provider_User_Mapping__c mapping : Trigger.new){
		if(mapping.User__c != null){
			mapping.OwnerId = mapping.User__c;
		}
	}

	// Validate the auth provider name
	AuthProviderUtil.validateAuthProviderName(
		Auth_Provider_User_Mapping__c.Auth_Provider_Name__c,
		trigger.new
	); 

	// Update the validation record
	AuthProviderUtil.updateUniqueValidation(
		new SObjectField[]{Auth_Provider_User_Mapping__c.Auth_Provider_Name__c, Auth_Provider_User_Mapping__c.User__c},
		Auth_Provider_User_Mapping__c.Auth_Provider_User_Id_Validation__c,
		trigger.new
	);
}