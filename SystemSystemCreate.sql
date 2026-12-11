USE [HAPPYCORES]
GO

/****** Object:  Table [system].[System]    Script Date: 28.11.2026 22:38:12 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE TABLE [system].[System](
	[SystemID] [int] NOT NULL,
	[Type] [int] NOT NULL,
	[Code] [nvarchar](10) NULL,
	[Name] [nvarchar](4000) NOT NULL,
	[Hint] [nvarchar](max) NULL,
	[Details] [varchar](4000) NOT NULL,
	[Group] [smallint] NOT NULL,
	[Lines] [smallint] NOT NULL,
	[Order] [smallint] NOT NULL,
	[Product] [int] NOT NULL,
	[Module] [int] NOT NULL,
	[Category] [int] NOT NULL,
	[Grants] [int] NOT NULL,
	[Delete] [int] NOT NULL,
	[Method] [int] NOT NULL,
	[Upper] [int] NOT NULL,
	[Refer] [int] NOT NULL,
	[TruvaID] [int] NOT NULL,
	[AlterCode] [varchar](40) NULL,
	[Level] [tinyint] NOT NULL,
	[Status] [tinyint] NOT NULL,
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
 CONSTRAINT [PK_system_System] PRIMARY KEY CLUSTERED 
(
	[SystemID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [HAPPYCORES_USERDATA],
	PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
) ON [HAPPYCORES_USERDATA] TEXTIMAGE_ON [HAPPYCORES_USERDATA]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [system].[SystemHistory])
)
GO

ALTER TABLE [system].[System] ADD  CONSTRAINT [DF_System_SystemID]  DEFAULT (NEXT VALUE FOR [system].[SystemID]) FOR [SystemID]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((1000)) FOR [Type]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ('') FOR [Code]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ('{}') FOR [Name]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ('{}') FOR [Hint]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ('{}') FOR [Details]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [Group]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [Lines]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [Order]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [Product]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [Module]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((1)) FOR [Category]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [Grants]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [Delete]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [Method]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [Upper]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [Refer]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [TruvaID]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ('') FOR [AlterCode]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((1)) FOR [Level]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((1)) FOR [Status]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [IsDefault]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [IsSpecial]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((1722)) FOR [IconID]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((1)) FOR [Active]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [CreatedBy]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ('HVSERVER') FOR [CreatedTerminal]
GO

ALTER TABLE [system].[System] ADD  DEFAULT (getdate()) FOR [CreatedAt]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ((0)) FOR [UpdatedBy]
GO

ALTER TABLE [system].[System] ADD  DEFAULT ('') FOR [UpdatedTerminal]
GO

ALTER TABLE [system].[System] ADD  DEFAULT (getdate()) FOR [UpdatedAt]
GO

