USE [HAPPYCORES]
GO

/****** Object:  Table [system].[Geographics]    Script Date: 28.11.2026 16:27:36 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE TABLE [system].[Geographics](
	[GeographicID] [int] NOT NULL,
	[GeographicType] [smallint] NOT NULL,
	[GeographicCode] [nvarchar](10) NULL,
	[GeographicName] [nvarchar](4000) NOT NULL,
	[GeographicHint] [nvarchar](4000) NOT NULL,
	[Details] [nvarchar](4000) NOT NULL,
	[UpperID] [int] NOT NULL,
	[ReferID] [int] NOT NULL,
	[AlterID] [int] NOT NULL,
	[IsoAlpha2Code] [nvarchar](3) NULL,
	[IsoAlpha3Code] [nvarchar](3) NULL,
	[IsoNumericCode] [int] NULL,
	[TruvaID] [int] NOT NULL,
	[ReferenceID] [int] NOT NULL,
	[ReferenceCode] [nvarchar](5) NULL,
	[GroupCode] [nvarchar](20) NULL,
	[AlterCode] [nvarchar](20) NULL,
	[Latitude] [numeric](18, 9) NULL,
	[Longitude] [numeric](18, 9) NULL,
	[DistanceToCityCenter] [smallint] NOT NULL,
	[DistanceToAirport] [smallint] NOT NULL,
	[MinutesToCityCenter] [smallint] NOT NULL,
	[MinutesToAirport] [smallint] NOT NULL,
	[TransferOrder] [smallint] NOT NULL,
	[ReturnTransferOrder] [smallint] NOT NULL,
	[LatestRecordedPopulation] [bigint] NULL,
	[FloatFrom] [numeric](18, 4) NOT NULL,
	[FloatTo] [numeric](18, 4) NOT NULL,
	[IntegerFrom] [int] NOT NULL,
	[IntegerTo] [int] NOT NULL,
	[Category] [tinyint] NOT NULL,
	[Level] [tinyint] NOT NULL,
	[Status] [tinyint] NOT NULL,
	[IsCommon] [bit] NOT NULL,
	[IsDefault] [bit] NOT NULL,
	[IsSpecial] [bit] NOT NULL,
	[IconID] [int] NOT NULL,
	[Version] [timestamp] NOT NULL,
	[Active] [tinyint] NOT NULL,
	[CreatedBy] [int] NULL,
	[CreatedTerminal] [varchar](60) NOT NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[UpdatedBy] [int] NULL,
	[UpdatedTerminal] [varchar](60) NOT NULL,
	[UpdatedAt] [datetime2](0) NULL,
	[ValidFrom] [datetime2](7) GENERATED ALWAYS AS ROW START NOT NULL,
	[ValidTo] [datetime2](7) GENERATED ALWAYS AS ROW END NOT NULL,
 CONSTRAINT [PK_system_Geographics] PRIMARY KEY CLUSTERED 
(
	[GeographicID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [HAPPYCORES_USERDATA],
	PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
) ON [HAPPYCORES_USERDATA]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [system].[GeographicsHistory])
)
GO

ALTER TABLE [system].[Geographics] ADD  CONSTRAINT [DF_Geographics_GeographicID]  DEFAULT (NEXT VALUE FOR [system].[GeographicID]) FOR [GeographicID]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((1131)) FOR [GeographicType]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ('') FOR [GeographicCode]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ('{}') FOR [GeographicName]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ('{}') FOR [GeographicHint]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ('{}') FOR [Details]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [UpperID]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [ReferID]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [AlterID]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ('') FOR [IsoAlpha2Code]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ('') FOR [IsoAlpha3Code]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [IsoNumericCode]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [TruvaID]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [ReferenceID]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ('') FOR [ReferenceCode]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ('') FOR [GroupCode]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ('') FOR [AlterCode]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [Latitude]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [Longitude]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [DistanceToCityCenter]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [DistanceToAirport]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [MinutesToCityCenter]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [MinutesToAirport]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [TransferOrder]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [ReturnTransferOrder]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [LatestRecordedPopulation]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [FloatFrom]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [FloatTo]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [IntegerFrom]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [IntegerTo]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((1)) FOR [Category]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((1)) FOR [Level]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((1)) FOR [Status]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [IsCommon]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [IsDefault]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [IsSpecial]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((670)) FOR [IconID]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((1)) FOR [Active]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [CreatedBy]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ('HVSERVER') FOR [CreatedTerminal]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT (getdate()) FOR [CreatedAt]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ((0)) FOR [UpdatedBy]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT ('') FOR [UpdatedTerminal]
GO

ALTER TABLE [system].[Geographics] ADD  DEFAULT (getdate()) FOR [UpdatedAt]
GO

