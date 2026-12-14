/* İstemcinin okuduğu yordam. Yetki istemez (ekran tanımları her oturum için aynıdır; hangi ekranın açılacağı
   [system].[RequireGrant] ile ayrıca denetlenir). Yalnızca aktif kayıtlar (Active = 1) döner.
   Sonuç 1 ScreenPages, 2 ScreenDefs, 3 ScreenColumns, 4 ScreenFilterOptions, 5 ScreenLookups. */
CREATE OR ALTER PROCEDURE [system].[GetScreenDefs]
(
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF ISNULL(@UserId, 0) <= 0
        EXECUTE [system].[RaiseError] 401, 0, N'The session is invalid; please sign in again.';

    SELECT P.[FormID], P.[Entity], P.[RecordType]
    FROM   [system].[ScreenPages] AS P
    WHERE  P.[Active] = 1
    ORDER BY P.[FormID];

    SELECT D.[Entity], D.[TypeValue], D.[Title], D.[FormID], D.[KeyField], D.[TypeFilter], D.[HasLanguage],
           D.[HasSubTypes], D.[ServerOrder], D.[SideEntity], D.[SideCaptionID], D.[SideTitle], D.[SideTypeField],
           D.[SideTypeValue], D.[SideKeyField], D.[SideFilterField], D.[SideFlat], D.[FilterField],
           D.[FilterCaptionID], D.[FilterTitle], D.[FilterLabelSet], D.[FilterEntity], D.[FilterEntityType],
           D.[FilterDefault], D.[FilterApplyToSide]
    FROM   [system].[ScreenDefs] AS D
    WHERE  D.[Active] = 1
    ORDER BY D.[Entity], D.[TypeValue];

    SELECT C.[Entity], C.[TypeValue], C.[FieldName], C.[Title], C.[Width], C.[CaptionID]
    FROM   [system].[ScreenColumns] AS C
           INNER JOIN [system].[ScreenDefs] AS D
                   ON D.[Entity] = C.[Entity] AND D.[TypeValue] = C.[TypeValue] AND D.[Active] = 1
    WHERE  C.[Active] = 1
    ORDER BY C.[Entity], C.[TypeValue], C.[ColumnOrder];

    SELECT O.[Entity], O.[TypeValue], O.[Value], O.[CaptionID], O.[Text]
    FROM   [system].[ScreenFilterOptions] AS O
           INNER JOIN [system].[ScreenDefs] AS D
                   ON D.[Entity] = O.[Entity] AND D.[TypeValue] = O.[TypeValue] AND D.[Active] = 1
    WHERE  O.[Active] = 1
    ORDER BY O.[Entity], O.[TypeValue], O.[OptionOrder];

    SELECT L.[Entity], L.[Field], L.[RecordType], L.[TargetEntity], L.[TargetType], L.[FilterField],
           L.[FilterValue], L.[LabelSets]
    FROM   [system].[ScreenLookups] AS L
    WHERE  L.[Active] = 1
    ORDER BY L.[Entity], L.[Field], L.[RecordType];
END
GO
