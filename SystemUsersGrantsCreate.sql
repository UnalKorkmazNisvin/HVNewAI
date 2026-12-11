USE [HAPPYCORES]
GO

/****** Object:  Table [system].[UsersGrants]    Script Date: 28.11.2026 21:58:40 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE TABLE [system].[UsersGrants](
	[GrantsID] [int] NOT NULL,
	[Type] [smallint] NOT NULL,
	[User] [int] NOT NULL,
	[Product] [int] NOT NULL,
	[Module] [int] NOT NULL,
	[Form] [int] NOT NULL,
	[Group] [int] NOT NULL,
	[SysType] [smallint] NOT NULL,
	[Details] [varchar](120) NULL,
	[Grants] [int] NOT NULL,
	[Delete] [int] NOT NULL,
	[Reports] [int] NOT NULL,
	[Status] [tinyint] NOT NULL,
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
 CONSTRAINT [PK_system_UsersGrants] PRIMARY KEY CLUSTERED 
(
	[GrantsID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [HAPPYCORES_USERDATA],
	PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
) ON [HAPPYCORES_USERDATA]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [system].[UsersGrantsHistory])
)
GO

ALTER TABLE [system].[UsersGrants] ADD  CONSTRAINT [DF_UsersGrants_GrantsID]  DEFAULT (NEXT VALUE FOR [system].[UsersGrantsID]) FOR [GrantsID]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ((1021)) FOR [Type]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ((0)) FOR [User]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ((0)) FOR [Product]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ((0)) FOR [Module]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ((0)) FOR [Form]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ((0)) FOR [Group]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ((0)) FOR [SysType]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ('{}') FOR [Details]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ((0)) FOR [Grants]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ((0)) FOR [Delete]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ((0)) FOR [Reports]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ((1)) FOR [Status]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ((1)) FOR [Active]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ((0)) FOR [CreatedBy]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ('HVSERVER') FOR [CreatedTerminal]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT (getdate()) FOR [CreatedAt]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ((0)) FOR [UpdatedBy]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT ('') FOR [UpdatedTerminal]
GO

ALTER TABLE [system].[UsersGrants] ADD  DEFAULT (getdate()) FOR [UpdatedAt]
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'Grants ID used for reference to a Grants within the database' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'GrantsID'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'Grants Type used for types of item group (1021 : Profiles, 1031 : Users).' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'Type'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'User ID of granted item from Users or System table(1021)' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'User'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'Product ID of granted item.([System].[SystemId Type = 1011]).' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'Product'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'Module ID of granted item.([System].[SystemId Type = 1012]).' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'Module'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'Form ID of granted item.([System].[SystemId Type = 1013, 1014]).' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'Form'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'Group ID of granted item.(in usual company-operator id from company-operator table)' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'Group'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'System Type of granted item.' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'SysType'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'Grants details if needed.' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'Details'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'Transaction handling level of user (1- (A)Admin, 2- (S)Supervisor, 3- (D)Delete, 4- (U)Update, 5- (C)Create, 6- (R)Read).' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'Grants'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'Record deletion level of user (1- (A)Admin, 2- (S)Supervisor, 3- (D)Delete.' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'Delete'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'Report handling level of user (1- (P)Preview, 2 - (X)Export), 3 - (L)Personal Data).' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'Reports'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'Status of the System' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'Active'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'User ID of the row inserted or last edited by' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'CreatedBy'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'User terminal name of the row inserted' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'CreatedTerminal'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'Current datetime of the row inserted' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants', @level2type=N'COLUMN',@level2name=N'CreatedAt'
GO

EXEC sys.sp_addextendedproperty @name=N'Description', @value=N'Grants of person-user  detail that are part of authorization system' , @level0type=N'SCHEMA',@level0name=N'system', @level1type=N'TABLE',@level1name=N'UsersGrants'
GO

