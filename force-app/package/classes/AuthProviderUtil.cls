/**
 * @author         Justus van den Berg (jfwberg@gmail.com)
 * @date           May 2023
 * @copyright      (c) 2023 Justus van den Berg
 * @license        MIT (See LICENSE file in the project root)
 * @description    Class containing the Auth Proivder Utilities
 * @false-positive PMD.AvoidGlobalModifier This is a utility that is designed to be called from a
 *                                         managed package. It can be used for a user's own custom
 *                                         Implementation, so global is the way to open up this
 *                                         utility for global use.
 */
@SuppressWarnings('PMD.AvoidGlobalModifier, PMD.CognitiveComplexity')
global with sharing class AuthProviderUtil implements Callable{

    /** **************************************************************************************************** **
     **                                          PRIVATE VARIABLES                                           **
     ** **************************************************************************************************** **/
    // Switch for allowing to test validation logic
    @TestVisible private static Boolean ignoreValidationInTest = true;

    /** **************************************************************************************************** **
     **                                          PRIVATE CONSTANTS                                           **
     ** **************************************************************************************************** **/
    // Describe log fields for input length validation
    private static final Schema.DescribeFieldResult[] LOG_FIELD_DESCRIBE_RESULTS = new Schema.DescribeFieldResult[]{
        Auth_Provider_Log__c.Auth_Provider_Name__c.getDescribe(),
        Auth_Provider_Log__c.User__c.getDescribe(),
        Auth_Provider_Log__c.Log_Id__c.getDescribe(),
        Auth_Provider_Log__c.Message__c.getDescribe()
    };

    // Describe mapping fields for input length validation
    private static final Schema.DescribeFieldResult[] MAP_FIELD_DESCRIBE_RESULTS = new Schema.DescribeFieldResult[]{
        Auth_Provider_User_Mapping__c.Auth_Provider_Name__c.getDescribe(),
        Auth_Provider_User_Mapping__c.User__c.getDescribe()
    };
    
    // Create a list of mapping fields with describes (these are the updateable fields only)
    private static final Schema.DescribeFieldResult[] HIS_FIELD_DESCRIBE_RESULTS = new Schema.DescribeFieldResult[]{
        Auth_Provider_Login_History__c.Auth_Provider_Name__c.getDescribe(),
        Auth_Provider_Login_History__c.User__c.getDescribe(),
        Auth_Provider_Login_History__c.Flow_Type__c.getDescribe(),
        Auth_Provider_Login_History__c.Timestamp__c.getDescribe(),
        Auth_Provider_Login_History__c.Success__c.getDescribe(),
        Auth_Provider_Login_History__c.Provider_Type__c.getDescribe(),
        Auth_Provider_Login_History__c.Login_Info__c.getDescribe()
    };

    // Add validation mesages
    @TestVisible private static final String LOG_INPUT_VALIDATION_MSG  = 'The fields "Auth_Provider_Name__c", "User__c", "Log_Id__c" and  "Message__c" on the sObject "Auth_Provider_Log__c" are mandatory and cannot be blank.';
    @TestVisible private static final String MAP_INPUT_VALIDATION_MSG  = 'The fields "Auth_Provider_Name__c" and "User__c" on the sObject "Auth_Provider_User_Mapping__c" are mandatory and cannot be blank.';
    @TestVisible private static final String HIS_INPUT_VALIDATION_MSG  = 'The fields "Auth_Provider_Name__c", "User__c", "Flow_Type__c" and "Timestamp__c" on the sObject "Auth_Provider_Login_History__c" are mandatory and cannot be blank.';
    
    // Trigger validation messages
    @TestVisible private static final String INVALID_AUTH_PROVIDER_MSG = 'The Auth Provider with DeveloperName "{0}" does not exist in the metadata. Please check your Auth Provider DeveloperName.';

    // Callable messages
    @TestVisible private static final String INVALID_METHOD_CALLED_MSG = 'The method {0} does not exist on class {1}.';

    @TestVisible private static final String INVALID_SESSION_ID        ='Invalid session Id received from the cookie header';
    @TestVisible private static final String UNEXPECTED_RESPONSE       ='Unexpected response whilst getting the session Id from the user info endpoint';


    /** **************************************************************************************************** **
     **                                           INTERFACE METHODS                                          **
     ** **************************************************************************************************** **/
    global Object call(String action, Map<String, Object> args) {
        switch on action {
            when 'insertLog' {
                insertLog(
                    (String) args.get('authProviderName'),
                    (String) args.get('userId'),
                    (String) args.get('logId'),
                    (String) args.get('message')
                );
                return null;
            }
            when 'checkUserMappingExists' {
                return checkUserMappingExists(
                    (String) args.get('authProviderName'),
                    (String) args.get('userId')
                );
            }
            when 'updateMappingLoginDetails' {
                updateMappingLoginDetails(
                    (String) args.get('authProviderName'),
                    (String) args.get('userId')
                );
                return null;
            }
            when 'getSubjectFromUserMapping' {
                return getSubjectFromUserMapping(
                    (String) args.get('authProviderName'),
                    (String) args.get('userId')
                );
            }
            when 'getAuthUserDataFromCookieHeader'{
                return getAuthUserDataFromCookieHeader(
                    (String) args.get('cookieHeader')
                );
            }
            when 'insertLoginHistoryRecord'{
                insertLoginHistoryRecord(
                    (String)  args.get('authProviderName'),
                    (String)  args.get('userId'),
                    (String)  args.get('flowType'),
                    (Datetime)args.get('timestamp'),
                    (Boolean) args.get('success'),
                    (String)  args.get('providerType'),
                    (String)  args.get('loginInfo')
                );
                return null;
            }
            when else {
                throw new AuthProviderUtilException(INVALID_METHOD_CALLED_MSG);
            }
        }
    }
    
    /** **************************************************************************************************** **
     **                                        GLOBAL SUPPORT METHODS                                        **
     ** **************************************************************************************************** **/
    /**
     * @description    Method to manage input validation for an Auth_Provider_Log__c record
     *                 This takes care of the boilerplate code when this utility is used from an Auth
     *                 Provider Class
     * @param          authProviderName           The DeveloperName of the auth provider
     * @param          userId                     The 18 character Id of the required user
     * @param          logId                      The Id of the related log. Usually this has the
     *                                            format of a GUID
     * @param          message                    The content of the message
     * @note           This code is not bulkified. Due to the nature of how it runs, it will (should)
     *                 only one record at a time.
     * @false-positive PMD.ExcessiveParameterList It's not that many parameters over the threshold of
     *                                            3. Imho this is still fine.
     */
    @SuppressWarnings('PMD.ExcessiveParameterList')
    global static void insertLog(String authProviderName, String userId, String logId, String message){

        // Validate the input values and specify the exception message to be thrown
        validateInput(
            new String[]{authProviderName,userId,logId,message},
            LOG_INPUT_VALIDATION_MSG
        );

        // Create a new log event and validate field lengths etc
        // These match the lengthts in the log object, so lets use those as they are already described
        Auth_Provider_Log_Event__e logEvent = new Auth_Provider_Log_Event__e(
            Auth_Provider_Name__c = (authProviderName.length() <= LOG_FIELD_DESCRIBE_RESULTS[0].getLength()) ? authProviderName : authProviderName.subString(0, LOG_FIELD_DESCRIBE_RESULTS[0].getLength()),
            User__c               = (userId.length()           <= LOG_FIELD_DESCRIBE_RESULTS[1].getLength()) ? userId           : userId.subString(0,           LOG_FIELD_DESCRIBE_RESULTS[1].getLength()),
            Log_Id__c             = (logId.length()            <= LOG_FIELD_DESCRIBE_RESULTS[2].getLength()) ? logId            : logId.subString(0,            LOG_FIELD_DESCRIBE_RESULTS[2].getLength()),
            Message__c            = (message.length()          <= LOG_FIELD_DESCRIBE_RESULTS[3].getLength()) ? message          : message.subString(0,          LOG_FIELD_DESCRIBE_RESULTS[3].getLength())
        );

        // Publish the event
        Eventbus.publish(logEvent); 
    }


    /**
     * @description Overload method with a few default values
     */
    global static void insertLoginHistoryRecord(String authProviderName, String userId, String flowType, Datetime timestamp){
        insertLoginHistoryRecord(authProviderName,userId, flowType, timestamp,true,null,null);
    }


    /**
     * @description    Method to manage input validation for an Auth_Provider_Log__c record
     *                 This takes care of the boilerplate code when this utility is used from an Auth
     *                 Provider Class
     * @param          authProviderName           The DeveloperName of the auth provider
     * @param          userId                     The 18 character Id of the required user
     * @param          flowType                   Initial or Refresh
     * @param          timestamp                  The timestamp of the login
     * @note           This code is not bulkified. Due to the nature of how it runs, it will (should)
     *                 only one record at a time.
     * @false-positive PMD.ExcessiveParameterList It's not that many parameters over the threshold of
     *                                            3. Imho this is still fine.
     */
    @SuppressWarnings('PMD.ExcessiveParameterList')
    global static void insertLoginHistoryRecord(String authProviderName, String userId, String flowType, Datetime timestamp, Boolean success, String providerType, String loginInfo){

        // Validate the input values and specify the exception message to be thrown
        validateInput(
            new String[]{authProviderName, userId, flowType, String.valueOf(timestamp)},
            HIS_INPUT_VALIDATION_MSG
        );

        // Create a new log event and validate field lengths etc
        // These match the lengthts in the log object, so lets use those as they are already described
        Auth_Provider_Login_History_Event__e hisEvent = new Auth_Provider_Login_History_Event__e(
            Auth_Provider_Name__c = (authProviderName.length() <= HIS_FIELD_DESCRIBE_RESULTS[0].getLength()) ? authProviderName : authProviderName.subString(0, HIS_FIELD_DESCRIBE_RESULTS[0].getLength()),
            User__c               = (userId.length()           <= HIS_FIELD_DESCRIBE_RESULTS[1].getLength()) ? userId           : userId.subString(          0, HIS_FIELD_DESCRIBE_RESULTS[1].getLength()),
            Flow_Type__c          = (flowType.length()         <= HIS_FIELD_DESCRIBE_RESULTS[2].getLength()) ? flowType         : flowType.subString(        0, HIS_FIELD_DESCRIBE_RESULTS[2].getLength()),
            Timestamp__c          = timestamp,
            Success__c            = success,
            Provider_Type__c      = String.isBlank(providerType) ? null : (providerType.length() <= HIS_FIELD_DESCRIBE_RESULTS[5].getLength()) ? providerType : providerType.subString(0, HIS_FIELD_DESCRIBE_RESULTS[5].getLength()),
            Login_Info__c         = String.isBlank(loginInfo)    ? null : (loginInfo?.length()   <= HIS_FIELD_DESCRIBE_RESULTS[6].getLength()) ? loginInfo    : loginInfo.subString(   0, HIS_FIELD_DESCRIBE_RESULTS[6].getLength())
        );

        // Publish the event
        Eventbus.publish(hisEvent); 
    }


    /**
     * @description Method to validate that a mapping exists, this can be used in in auth provider to
     *              throw a specific error before trying the token callout
     * @param       authProviderName The DeveloperName of the auth provider
     * @param       userId           The 18 character Id of the required user
     * @return      True if a mapping records exists, false by default
     */
    global static Boolean checkUserMappingExists(String authProviderName, String userId){
        return getUserMappingRecord(authProviderName,userId) != null;
    }


    /**
     * @description    Method to update the mapping record's login details on successful token request
     * @param          authProviderName      The DeveloperName of the auth provider
     * @param          userId                The 18 character Id of the required user
     */
    global static void updateMappingLoginDetails(String authProviderName, String userId){

        // Validate the input values and specify the exception message to be thrown
        validateInput(
            new String[]{authProviderName,userId},
            MAP_INPUT_VALIDATION_MSG
        );

        // Validate mapping input
        Auth_Provider_User_Mapping_Event__e mappingEvent = new Auth_Provider_User_Mapping_Event__e(
            Auth_Provider_Name__c = (authProviderName.length() <= MAP_FIELD_DESCRIBE_RESULTS[0].getLength()) ? authProviderName : authProviderName.subString(0, MAP_FIELD_DESCRIBE_RESULTS[0].getLength()),
            User__c               = (userId.length()           <= MAP_FIELD_DESCRIBE_RESULTS[1].getLength()) ? userId           : userId.subString(0,           MAP_FIELD_DESCRIBE_RESULTS[1].getLength())
        );

        // Publish the event
        Eventbus.publish(mappingEvent); 
    }


    /**
     * @description Method that returns the contents of the Target_User_Identifier__c field from the
     *              user mapping record that matches the Auth Provider and User Id combination.
     *              If there is no mapping null will be returned. This should be used together with the
     *              check credentials exists method.
     * @param       authProviderName The DeveloperName of the auth provider
     * @param       userId           The 18 character Id of the required user
     * @return      Target_User_Identifier__c value from the related mapping record
     */
    global static String getSubjectFromUserMapping(String authProviderName, String userId){
        return getUserMappingRecord(authProviderName,userId)?.Target_User_Identifier__c;
    }


    /**
     * @description Method that returns the Auth Data of the currently Logged in User
     *              This can be used with per user auth providers
     * @param       cookieHeader The list of cookies that come from the
     * @return      Auth.UserData object for the currently logged in user
     */
    global static Auth.UserData getAuthUserDataFromCookieHeader(String cookieHeader){
        return getAuthUserDataFromSessionId(
            getSessionIdFromCookieHeader(cookieHeader)
        );
    }


    /** **************************************************************************************************** **
     **                                       PRIVATE SUPPORT METHODS                                        **
     ** **************************************************************************************************** **/
    /**
     * @description Method to get a user mapping record with user permissions
     * @param       authProviderName The DeveloperName of the auth provider
     * @param       userId           The 18 character Id of the required user
     * @return      The Auth_Provider_User_Mapping__c record
     */
    private static Auth_Provider_User_Mapping__c getUserMappingRecord(String authProviderName, String userId){
        
        Auth_Provider_User_Mapping__c[] mappings = [
            SELECT Id, Number_of_Logins__c, Target_User_Identifier__c
            FROM Auth_Provider_User_Mapping__c
            WHERE User__c = :userId AND Auth_Provider_Name__c = :authProviderName
            WITH USER_MODE LIMIT 1
        ];
        return mappings.isEmpty() ? null : mappings[0];
    }


    /**
     * @description Method to get the session Id from a Cookie header value
     * @param  cookieHeader The header containing all cookies
     * @return      The Session Id for the logged in user
     */
    private static String getSessionIdFromCookieHeader(String cookieHeader){
        return cookieHeader?.subStringAfter('sid=')?.substringBefore(';');
    }


    /**
     * @description Method to get the session Id from a Cookie header value
     * @param  sessionId The session Id of the logge din user
     * @return All availible user data based on the session Id
     */
    private static Auth.UserData getAuthUserDataFromSessionId(String sessionId){
        
        // Validate session Id
        if(String.isBlank(sessionId)){
            throw new AuthProviderUtilException(INVALID_SESSION_ID);
        }
        
        // Call the user info endpoint with the session Id
        Map<String,Object> userInfoMap = (Map<String,Object>) JSON.deserializeUntyped(
            new utl.Rst(URL.getOrgDomainURL().toExternalForm(), sessionId)
                .setEndpoint('/services/oauth2/userinfo')
                .call()
                .getResponse()
                .getBody()
        );

        // Check the response was OK
        if(userInfoMap != null && userInfoMap.containsKey('user_id')){
            return new Auth.UserData(
                (String) userInfoMap.get('user_id'),
                (String) userInfoMap.get('given_name'), 
                (String) userInfoMap.get('family_name'),
                (String) userInfoMap.get('name'),
                (String) userInfoMap.get('email'),
                (String) userInfoMap.get('profile'),
                (String) userInfoMap.get('preferred_username'),
                (String) userInfoMap.get('locale'),
                null,  // Provider
                null,  // Site login
                null   // Attribute map
            );
        }
        
        // throw an error in case something goes wrong
        throw new StringException(UNEXPECTED_RESPONSE);
    }


    /** **************************************************************************************************** **
     **                                       TRIGGER UTILITY METHODS                                        **
     ** **************************************************************************************************** **/
    /**
     * @description Method to validate an auth provider exists in the metadata
     * @param       sObjectField The SObjectField object that needs to be referenced
     * @param       records      A list of SObject records
     */
    public static void validateAuthProviderName(SObjectField sObjectField, SObject[] records){

        // Don't run this validation in tests: Auth Providers cannot be mocked in a test
        if(Test.isRunningTest() && ignoreValidationInTest){
            return;
        }
        
        String fieldName = String.valueOf(sObjectField);
        Set<String> authProviderNames = new Set<String>{};
        Set<String> existingAuthProviderNames = new Set<String>{};

        // Get all auth providers in the trigger
        for(SObject record : records){
            authProviderNames.add(((String)record.get(fieldName)).toLowerCase());
        }

        // Get all existing auth provider records
        for(AuthProvider authProvider : [SELECT DeveloperName FROM AuthProvider WHERE DeveloperName IN :authProviderNames WITH SYSTEM_MODE]){
            existingAuthProviderNames.add(authProvider.DeveloperName.toLowerCase());
        }

        // Validate for each record that the auth provider exists or add an error to the record
        for(SObject record : records){
            if(!existingAuthProviderNames.contains(((String) record.get(fieldName)).toLowerCase())){
                record.addError(String.format(INVALID_AUTH_PROVIDER_MSG, new String[]{(String) record.get(fieldName)}));
            }
        }
    }


    /**
     * @description Method to concatenate multiple fields into a single field to generate a unique
     *              combined valued
     * @param       concatFields The fields to concatenate
     * @param       targetField  The target field to apply the value to
     * @param       records      A list of SObject records
     */
    public static void updateUniqueValidation(SObjectField[] concatFields, SObjectField targetField, SObject[] records){
        for(SObject record : records){
            record.put(
                String.valueOf(targetField),
                record.get(String.valueOf(concatFields[0])) + '_' + record.get(String.valueOf(concatFields[1]))
            );
        }
    }


    /** Persist every log in the delivered event batch. */
    public static void insertLogRecord(Auth_Provider_Log_Event__e[] events){
        new EventHandler().insertLogs(events);
    }

    /** Persist every login history event in the delivered batch. */
    public static void insertHistoryRecord(Auth_Provider_Login_History_Event__e[] events){
        new EventHandler().insertHistory(events);
    }

    /** Count every login event, including repeated mappings in the same batch. */
    public static void updateMappingRecord(Auth_Provider_User_Mapping_Event__e[] events){
        new EventHandler().updateMappings(events);
    }

    // Subscribers must update mappings owned by other users. Keep elevated access
    // separate from the global, user-mode mapping lookup methods.
    private without sharing class EventHandler {
        private String mappingKey(String providerName, String userId){
            return (providerName + '_' + userId).toLowerCase();
        }

        public void insertLogs(Auth_Provider_Log_Event__e[] events){
            if(events == null || events.isEmpty()){return;}
            List<Auth_Provider_Log__c> logs = new List<Auth_Provider_Log__c>();
            for(Auth_Provider_Log_Event__e event : events){
                logs.add(new Auth_Provider_Log__c(
                    Auth_Provider_Name__c = event.Auth_Provider_Name__c,
                    User__c = event.User__c,
                    Log_Id__c = event.Log_Id__c,
                    Message__c = event.Message__c
                ));
            }
            insert as system logs;

            Map<String, Id> lastLogIds = new Map<String, Id>();
            for(Auth_Provider_Log__c log : logs){
                lastLogIds.put(mappingKey(log.Auth_Provider_Name__c, log.User__c), log.Id);
            }
            Set<String> keys = lastLogIds.keySet();
            List<Auth_Provider_User_Mapping__c> mappings = [
                SELECT Id, Auth_Provider_User_Id_Validation__c
                FROM Auth_Provider_User_Mapping__c
                WHERE Auth_Provider_User_Id_Validation__c IN :keys
                WITH SYSTEM_MODE
            ];
            for(Auth_Provider_User_Mapping__c mapping : mappings){
                mapping.Last_Auth_Provider_Log__c = lastLogIds.get(mapping.Auth_Provider_User_Id_Validation__c.toLowerCase());
            }
            if(!mappings.isEmpty()){update as system mappings;}
        }

        public void insertHistory(Auth_Provider_Login_History_Event__e[] events){
            if(events == null || events.isEmpty()){return;}
            List<Auth_Provider_Login_History__c> records = new List<Auth_Provider_Login_History__c>();
            for(Auth_Provider_Login_History_Event__e event : events){
                records.add(new Auth_Provider_Login_History__c(
                    Auth_Provider_Name__c = event.Auth_Provider_Name__c,
                    User__c = event.User__c,
                    Flow_Type__c = event.Flow_Type__c,
                    Timestamp__c = event.Timestamp__c,
                    Success__c = event.Success__c,
                    Provider_Type__c = event.Provider_Type__c,
                    Login_Info__c = event.Login_Info__c
                ));
            }
            insert as system records;
        }

        public void updateMappings(Auth_Provider_User_Mapping_Event__e[] events){
            if(events == null || events.isEmpty()){return;}
            Map<String, Integer> counts = new Map<String, Integer>();
            for(Auth_Provider_User_Mapping_Event__e event : events){
                String key = mappingKey(event.Auth_Provider_Name__c, event.User__c);
                counts.put(key, counts.containsKey(key) ? counts.get(key) + 1 : 1);
            }
            Set<String> keys = counts.keySet();
            // Lock before reading counters to avoid losing concurrent increments.
            List<Auth_Provider_User_Mapping__c> mappings = [
                SELECT Id, Auth_Provider_User_Id_Validation__c, Number_of_Logins__c
                FROM Auth_Provider_User_Mapping__c
                WHERE Auth_Provider_User_Id_Validation__c IN :keys
                WITH SYSTEM_MODE FOR UPDATE
            ];
            for(Auth_Provider_User_Mapping__c mapping : mappings){
                mapping.Last_Login_Date__c = Datetime.now();
                mapping.Number_of_Logins__c = (mapping.Number_of_Logins__c == null ? 0 : mapping.Number_of_Logins__c)
                    + counts.get(mapping.Auth_Provider_User_Id_Validation__c.toLowerCase());
            }
            if(!mappings.isEmpty()){update as system mappings;}
        }
    }


    /** **************************************************************************************************** **
     **                                       PRIVATE UTILITY METHODS                                        **
     ** **************************************************************************************************** **/
    /**
     * @description    Method to validate empty input values when creating the log
     * @param          inputs                    The list of strings to validate if they are blank
     * @param          exceptionMessage          The exception message that will be shown to the user
     * @throws         AuthProviderUtilException Any input that is check is blank (null or empty)
     * @false-positive PMD.OneDeclarationPerLine This is a declaration inside a for loop for
     *                                           optimization. This is still easily readable and has no
     *                                           big impact
     */
    @SuppressWarnings('PMD.OneDeclarationPerLine')
    private static void validateInput(String[] inputs, String exceptionMessage){
        for(Integer i=0, max=inputs.size();i<max;i++){
            if(String.isBlank(inputs[i])){
                throw new AuthProviderUtilException(exceptionMessage);
            }
        }
    }
    

    /** **************************************************************************************************** **
     **                                      PRIVATE EXCEPTION CLASSES                                       **
     ** **************************************************************************************************** **/
    /**
     * @description Custom Exception thrown when there is an issue with any of the utilities
     */
    @TestVisible
    private class AuthProviderUtilException extends Exception{}
}