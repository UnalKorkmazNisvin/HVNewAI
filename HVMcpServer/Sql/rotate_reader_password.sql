/* ============================================================================
   hv_mcp_reader parolasını değiştirir.

   Parola komut satırına yazılmaz; sqlcmd ortam değişkenlerini betik değişkeni olarak okur:
     set HVMCP_PASSWORD=<yeni parola>
     sqlcmd -S NISWIN52\MSSQLSERVER01 -d master -E -C -b -i rotate_reader_password.sql
     set HVMCP_PASSWORD=
   Parolada tek tırnak (') kullanmayın.

   Ardından: Claude masaüstü › Settings › Extensions › HappyVerse DB › Password alanına yeni
   parolayı girin (Windows Credential Manager'da saklanır) ve uzantıyı yeniden başlatın.
   ============================================================================ */
SET NOCOUNT ON;
GO
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE [name] = N'hv_mcp_reader')
BEGIN
  THROW 50000, N'hv_mcp_reader login bulunamadı.', 1;
END
GO
ALTER LOGIN [hv_mcp_reader] WITH PASSWORD = N'$(HVMCP_PASSWORD)', CHECK_POLICY = ON;
GO
PRINT N'hv_mcp_reader parolası değiştirildi.';
GO
