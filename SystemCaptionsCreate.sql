USE [HAPPYCORES]
GO

/****** Object:  Table [system].[Captions]    Script Date: 28.11.2026 16:26:10 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE TABLE [system].[Captions](
	[CaptionID] [int] NOT NULL,
	[CaptionType] [smallint] NOT NULL,
	[CaptionCode] [nvarchar](20) NULL,
	[CaptionName] [nvarchar](4000) NOT NULL,
	[CaptionHint] [nvarchar](max) NULL,
	[Group] [smallint] NOT NULL,
	[Line] [smallint] NOT NULL,
	[Order] [smallint] NOT NULL,
	[TruvaID] [int] NOT NULL,
	[ReferenceID] [int] NOT NULL,
	[GroupCode] [nvarchar](20) NULL,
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
 CONSTRAINT [PK_system_Captions] PRIMARY KEY CLUSTERED 
(
	[CaptionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [HAPPYCORES_USERDATA],
	PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
) ON [HAPPYCORES_USERDATA] TEXTIMAGE_ON [HAPPYCORES_USERDATA]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [system].[CaptionsHistory])
)
GO

ALTER TABLE [system].[Captions] ADD  CONSTRAINT [DF_Captions_CaptionID]  DEFAULT (NEXT VALUE FOR [system].[CaptionID]) FOR [CaptionID]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((1003)) FOR [CaptionType]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ('') FOR [CaptionCode]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ('{}') FOR [CaptionName]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ('{}') FOR [CaptionHint]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((1001)) FOR [Group]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((0)) FOR [Line]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((0)) FOR [Order]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((0)) FOR [TruvaID]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((0)) FOR [ReferenceID]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ('') FOR [GroupCode]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((1)) FOR [Category]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((1)) FOR [Level]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((1)) FOR [Status]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((0)) FOR [IsGroup]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((0)) FOR [IsDefault]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((0)) FOR [IsSpecial]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((0)) FOR [IconID]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((1)) FOR [Active]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((0)) FOR [CreatedBy]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ('HVSERVER') FOR [CreatedTerminal]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT (getdate()) FOR [CreatedAt]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ((0)) FOR [UpdatedBy]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT ('') FOR [UpdatedTerminal]
GO

ALTER TABLE [system].[Captions] ADD  DEFAULT (getdate()) FOR [UpdatedAt]
GO

