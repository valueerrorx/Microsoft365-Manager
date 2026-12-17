@memV1
TECH^auth^electronToken^USE_ELECTRON_GRAPH_TOKEN all platforms; pwsh env MS365_GRAPH_ACCESS_TOKEN; Linux disk cache off when libsecret/keyring fails (token stays in Electron process)
RULE^upn^order^givenFirst|surnameFirst in upnOrderStore+localStorage ms365.upnOrder; default givenFirst; PS -UpnOrder
PATH^upn^helpers^src/utils/upn.js buildUpn(+order); create scripts/update-user-passwords.ps1
PATH^roles^whitelist^config/managed-directory-roles.json drives RolesView
RULE^license^explicit^create flow passes -LicenseSkuId from UI dropdown; PS no longer guesses A3 SKU by name
PATH^license^skus^usersStore.licenses via IPC get-licenses (scripts/get-ms365-licenses.ps1); labels src/utils/licenseLabel.js
RULE^domain^active^active domain = tenant default VerifiedDomain; resolved in ensure-graph-connection.ps1, cached userData/tenant-domain.json as lastKnownTenantDomain, passed to update-user-passwords.ps1 -TenantDomain
IPC^domain^list^get-tenant-domains -> scripts/get-tenant-domains.ps1 {domains[{name,isDefault,isInitial,type}],defaultDomain}
IPC^domain^pick^set-active-domain pins domain in userData/tenant-domain.json; pinned wins over script tenantDomain in onGraphResponse
RULE^import^officeStamp^update-user-passwords.ps1 sets OfficeLocation="SJ YYYY/YY" (new SY from Sept) on every CSV user w/o own Büro incl existing → leavers = no current stamp; JS copy in CreateUsersView schoolYearOffice
RULE^batch^idField^CSV ID col (Schülerkennzahl/BPKBF/bPK:BF/ID) → Graph postalCode (BMB Bildungsportal), not jobTitle; batch IPC set-postal-codes; create flow radio idAs → -IdTarget PostalCode|JobTitle on update-user-passwords.ps1 (CSV col ID, new+existing); Position exclusive w/ klasseAs
RULE^import^klasseAs^CSV Klasse col → UI radio (CreateUsersView klasseAs) abteilung=department | position=jobTitle; mapped in usersStore.runBulkCreate → PS CSV col Position; existing users only w/ -UpdateDepartment
RULE^csv^encoding^decodeCsvBuffer: UTF-8 (fatal) else windows-1252 (not latin1); Č/Ć not in cp1252 → lost by Excel ANSI save → users must save "CSV UTF-8"; store warns on "?" in names
