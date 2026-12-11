USE [HAPPYCORES]
GO

/****** Object:  Table [system].[Commons]    Script Date: 28.11.2026 16:26:33 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE TABLE [system].[Commons](
	[CommonID] [int] NOT NULL,
	[CommonType] [int] NOT NULL,
	[CommonCode] [nvarchar](10) NULL,
	[CommonName] [nvarchar](4000) NOT NULL,
	[CommonHint] [nvarchar](4000) NOT NULL,
	[CommonDetails] [nvarchar](4000) NOT NULL,
	[Group] [smallint] NOT NULL,
	[Lines] [smallint] NOT NULL,
	[Order] [smallint] NOT NULL,
	[TruvaID] [int] NOT NULL,
	[ReferenceID] [int] NOT NULL,
	[OptionsID] [int] NOT NULL,
	[GroupCode] [nvarchar](20) NULL,
	[AlterCode] [nvarchar](20) NULL,
	[DateFrom] [date] NULL,
	[DateTo] [date] NULL,
	[CommonFloat] [numeric](18, 3) NOT NULL,
	[CommonInt] [int] NOT NULL,
	[Category] [tinyint] NOT NULL,
	[Level] [tinyint] NOT NULL,
	[Status] [tinyint] NOT NULL,
	[IsGroup] [tinyint] NOT NULL,
	[IsDefault] [tinyint] NOT NULL,
	[IsSpecial] [tinyint] NOT NULL,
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
 CONSTRAINT [PK_system_Commons] PRIMARY KEY CLUSTERED 
(
	[CommonID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [HAPPYCORES_USERDATA],
	PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
) ON [HAPPYCORES_USERDATA]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [system].[CommonsHistory])
)
GO

ALTER TABLE [system].[Commons] ADD  CONSTRAINT [DF_Commons_CommonID]  DEFAULT (NEXT VALUE FOR [system].[CommonID]) FOR [CommonID]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((1003)) FOR [CommonType]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ('') FOR [CommonCode]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ('{}') FOR [CommonName]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ('{}') FOR [CommonHint]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ('{}') FOR [CommonDetails]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((1001)) FOR [Group]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((0)) FOR [Lines]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((0)) FOR [Order]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((0)) FOR [TruvaID]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((0)) FOR [ReferenceID]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((0)) FOR [OptionsID]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ('') FOR [GroupCode]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ('') FOR [AlterCode]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT (getdate()) FOR [DateFrom]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT (getdate()) FOR [DateTo]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((0)) FOR [CommonFloat]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((0)) FOR [CommonInt]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((1)) FOR [Category]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((1)) FOR [Level]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((1)) FOR [Status]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((0)) FOR [IsGroup]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((0)) FOR [IsDefault]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((0)) FOR [IsSpecial]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((1795)) FOR [IconID]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((1)) FOR [Active]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((0)) FOR [CreatedBy]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ('HVSERVER') FOR [CreatedTerminal]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT (getdate()) FOR [CreatedAt]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ((0)) FOR [UpdatedBy]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT ('') FOR [UpdatedTerminal]
GO

ALTER TABLE [system].[Commons] ADD  DEFAULT (getdate()) FOR [UpdatedAt]
GO

