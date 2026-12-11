USE [HAPPYCORES]
GO

/****** Object:  Table [system].[Financials]    Script Date: 28.11.2026 16:26:59 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE TABLE [system].[Financials](
	[FinancialID] [int] NOT NULL,
	[FinancialType] [int] NOT NULL,
	[FinancialCode] [nvarchar](10) NULL,
	[FinancialName] [nvarchar](4000) NOT NULL,
	[FinancialHint] [nvarchar](4000) NOT NULL,
	[Details] [nvarchar](4000) NOT NULL,
	[Group] [smallint] NOT NULL,
	[Order] [smallint] NOT NULL,
	[IsoAlpha2Code] [nvarchar](3) NULL,
	[IsoAlpha3Code] [nvarchar](3) NULL,
	[IsoNumericCode] [int] NULL,
	[TruvaID] [int] NOT NULL,
	[ReferenceID] [int] NOT NULL,
	[OptionsID] [int] NOT NULL,
	[GroupCode] [nvarchar](20) NULL,
	[AlterCode] [nvarchar](20) NULL,
	[FloatFrom] [numeric](18, 4) NOT NULL,
	[FloatTo] [numeric](18, 4) NOT NULL,
	[IntegerFrom] [int] NOT NULL,
	[IntegerTo] [int] NOT NULL,
	[Decimals] [tinyint] NOT NULL,
	[Category] [tinyint] NOT NULL,
	[Level] [tinyint] NOT NULL,
	[Status] [tinyint] NOT NULL,
	[IsCommon] [tinyint] NOT NULL,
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
 CONSTRAINT [PK_system_Financials] PRIMARY KEY CLUSTERED 
(
	[FinancialID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [HAPPYCORES_USERDATA],
	PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
) ON [HAPPYCORES_USERDATA]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [system].[FinancialsHistory])
)
GO

ALTER TABLE [system].[Financials] ADD  CONSTRAINT [DF_Financials_FinancialID]  DEFAULT (NEXT VALUE FOR [system].[FinancialID]) FOR [FinancialID]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((1131)) FOR [FinancialType]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ('') FOR [FinancialCode]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ('{}') FOR [FinancialName]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ('{}') FOR [FinancialHint]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ('{}') FOR [Details]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((1001)) FOR [Group]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [Order]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ('') FOR [IsoAlpha2Code]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ('') FOR [IsoAlpha3Code]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [IsoNumericCode]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [TruvaID]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [ReferenceID]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [OptionsID]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ('') FOR [GroupCode]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ('') FOR [AlterCode]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [FloatFrom]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [FloatTo]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [IntegerFrom]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [IntegerTo]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [Decimals]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((1)) FOR [Category]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((1)) FOR [Level]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((1)) FOR [Status]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [IsCommon]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [IsDefault]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [IsSpecial]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((1023)) FOR [IconID]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((1)) FOR [Active]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [CreatedBy]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ('HVSERVER') FOR [CreatedTerminal]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT (getdate()) FOR [CreatedAt]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ((0)) FOR [UpdatedBy]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT ('') FOR [UpdatedTerminal]
GO

ALTER TABLE [system].[Financials] ADD  DEFAULT (getdate()) FOR [UpdatedAt]
GO

