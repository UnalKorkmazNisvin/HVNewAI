/* HappyVerse API Server - auth tablolarının kullanıcı FK'lerini [system].[Users] tablosuna taşır
   001_auth_schema.sql eski sürümüyle (tssystem.Users) kurulmuş veritabanları içindir. Tekrar çalıştırılabilir.
   auth tablolarında [system].[Users] içinde karşılığı olmayan UsersID varsa ADD CONSTRAINT hata verir
   ve hiçbir şey değişmez; önce o kayıtları düzeltin:
     SELECT C.UsersID FROM auth.UserCredential AS C
     WHERE NOT EXISTS (SELECT 1 FROM [system].[Users] AS U WHERE U.UsersID = C.UsersID); */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
BEGIN TRANSACTION;

IF EXISTS (SELECT 1 FROM sys.foreign_keys
           WHERE name = N'FK_auth_UserCredential_Users'
           AND   referenced_object_id <> OBJECT_ID(N'[system].[Users]'))
BEGIN
    ALTER TABLE auth.UserCredential DROP CONSTRAINT FK_auth_UserCredential_Users;
    ALTER TABLE auth.UserCredential WITH CHECK
        ADD CONSTRAINT FK_auth_UserCredential_Users FOREIGN KEY (UsersID) REFERENCES [system].[Users] (UsersID);
END;

IF EXISTS (SELECT 1 FROM sys.foreign_keys
           WHERE name = N'FK_auth_RefreshToken_Users'
           AND   referenced_object_id <> OBJECT_ID(N'[system].[Users]'))
BEGIN
    ALTER TABLE auth.RefreshToken DROP CONSTRAINT FK_auth_RefreshToken_Users;
    ALTER TABLE auth.RefreshToken WITH CHECK
        ADD CONSTRAINT FK_auth_RefreshToken_Users FOREIGN KEY (UsersID) REFERENCES [system].[Users] (UsersID);
END;

COMMIT TRANSACTION;
GO
