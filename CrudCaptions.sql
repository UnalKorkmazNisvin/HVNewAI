USE [HAPPYCORES]
GO

/****** Object:  StoredProcedure [system].[CrudCaptions]    Script Date: 28.11.2026 16:01:47 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE PROCEDURE [system].[CrudCaptions] 
  (
    @CaptionID  [int],
    @CaptionType  [smallint],
    @CaptionCode  [nvarchar] (40),
    @CaptionName  [nvarchar] (MAX),
    @CaptionHint  [nvarchar] (MAX),
    @Group  [smallint],
    @Line  [smallint],
    @Order  [smallint],
    @TruvaID  [int],
    @ReferenceID  [int],
    @GroupCode  [nvarchar] (40),
    @Category  [tinyint],
    @Level  [tinyint],
    @Status  [tinyint],
    @IsGroup  [tinyint],
    @IsDefault  [tinyint],
    @IsSpecial  [tinyint],
    @Active  [tinyint],
    @IconID  [smallint],
    @UserId  [int],
    @UserTerminal  [nvarchar] (60),
    @Request  [varchar] (12)
  )
WITH EXECUTE AS CALLER
AS
BEGIN
  SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
  SET NOCOUNT ON
  BEGIN TRY
    BEGIN TRANSACTION
    DECLARE @ItemID [int] = 0
    DECLARE @Result [tinyint] = 1
    IF @Request = 'CREATE'
    BEGIN
	    SELECT @CaptionID = NEXT VALUE FOR [system].[CaptionID]
        IF @CaptionType = 1003 SELECT @CaptionCode = 'CAP' + CAST(@CaptionID AS VARCHAR(6)) ELSE
		                          SELECT @CaptionCode = 'MSG' + CAST(@CaptionID AS VARCHAR(6))  
        INSERT INTO [system].[Captions]
           ([CaptionID]
           ,[CaptionType]
           ,[CaptionCode]
           ,[CaptionName]
           ,[CaptionHint]
           ,[Group]
           ,[Line]
           ,[Order]
           ,[TruvaID]
           ,[ReferenceID]
           ,[GroupCode]
           ,[Category]
           ,[Level]
           ,[IconID]
           ,[CreatedBy]
           ,[CreatedTerminal]
           )
        VALUES
        (
    		    @CaptionID,
            @CaptionType,
            @CaptionCode,
            @CaptionName,
            @CaptionHint,
            @Group,
            @Line,
            @Order,
            @TruvaID,
            @ReferenceID,
            @GroupCode,
            @Category,
            @Level,
            @IconID,
            @UserId,
            @UserTerminal
        )
      SELECT @ItemID = @CaptionID
    END ELSE IF @Request = 'UPDATE'
    BEGIN
        UPDATE   [system].[Captions] SET
                 [CaptionCode]  = @CaptionCode,
                 [CaptionName]  = @CaptionName,
                 [CaptionHint]  = @CaptionHint,
                 [Group]        = @Group,
                 [Line]         = @Line,
                 [Order]        = @Order,
                 [TruvaID]      = @TruvaID,
                 [ReferenceID]  = @ReferenceID,
                 [GroupCode]    = @GroupCode,
                 [Category]     = @Category,
                 [Level]        = @Level,
                 [Status]       = @Status,
                 [IsDefault]    = @IsDefault,
                 [IsSpecial]    = @IsSpecial,
                 [IconID]       = @IconID,
                 [UpdatedBy]    = @UserID,
                 [UpdatedTerminal] = @UserTerminal,
                 [UpdatedAt]    = GETDATE()
        WHERE    [CaptionID]    = @CaptionID
        AND      [CaptionType]  = @CaptionType
      SELECT @ItemID = @CaptionID
    END ELSE IF @Request = 'DELETE'
    BEGIN
      UPDATE     [system].[Captions] SET
                 [Active]       = 9,
                 [UpdatedBy]    = @UserID,
                 [UpdatedTerminal] = @UserTerminal,
                 [UpdatedAt]    = GETDATE()
      WHERE      [CaptionID]    = @CaptionID
      AND        [CaptionType]  = @CaptionType
      SELECT @ItemID = @CaptionID
    END
    IF (@@TRANCOUNT > 0) COMMIT TRANSACTION
    SELECT @ItemID AS ItemID, @Result AS RequestResult
  END TRY
  BEGIN CATCH
    IF @@TRANCOUNT > 0
    BEGIN
      ROLLBACK TRANSACTION
    END
    EXECUTE [system].[ErrorLoger]
    SELECT -1 AS ItemID, -1 AS RequestResult
  END CATCH
END
GO

