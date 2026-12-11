USE [HAPPYCORES]
GO

/****** Object:  Table [system].[Users]    Script Date: 28.11.2026 16:25:29 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE TABLE [system].[Users](
	[UsersID] [int] NOT NULL,
	[FirstName] [nvarchar](80) NOT NULL,
	[LastName] [nvarchar](80) NOT NULL,
	[FullName] [nvarchar](180) NOT NULL,
	[LoginName] [nvarchar](120) NULL,
	[Password] [nvarchar](120) NULL,
	[UserType] [smallint] NOT NULL,
	[LevelID] [int] NOT NULL,
	[ProfileID] [int] NOT NULL,
	[ManagerID] [int] NOT NULL,
	[DepartmentID] [int] NOT NULL,
	[LanguageID] [int] NOT NULL,
	[TruvaID] [int] NOT NULL,
	[EmployeeID] [int] NOT NULL,
	[HireDate] [date] NULL,
	[BirthDate] [date] NULL,
	[Gender] [nchar](1) NULL,
	[MaritalStatus] [nchar](1) NULL,
	[Details] [nvarchar](4000) NULL,
	[Grants] [varchar](4000) NULL,
	[LanguageCode] [varchar](3) NULL,
	[TerminalName] [nvarchar](160) NULL,
	[UserIDCode] [nvarchar](120) NULL,
	[PhoneNumber] [nvarchar](40) NULL,
	[EmailAddress] [nvarchar](120) NULL,
	[ContactName] [nvarchar](120) NULL,
	[ContactPhone] [nvarchar](120) NULL,
	[Title] [nvarchar](50) NULL,
	[Languages] [nvarchar](120) NULL,
	[Theme] [nvarchar](120) NULL,
	[Token] [varchar](180) NULL,
	[Notes] [nvarchar](512) NULL,
	[PersonIdCode] [nvarchar](20) NULL,
	[Category] [tinyint] NULL,
	[Level] [tinyint] NULL,
	[Status] [tinyint] NULL,
	[IsBlackList] [tinyint] NOT NULL,
	[IsExternal] [tinyint] NOT NULL,
	[IsSpecial] [tinyint] NOT NULL,
	[IsDefault] [tinyint] NULL,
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
 CONSTRAINT [PK_system_Users] PRIMARY KEY CLUSTERED 
(
	[UsersID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [HAPPYCORES_USERDATA],
	PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
) ON [HAPPYCORES_USERDATA]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [system].[UsersHistory])
)
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [LastName]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [FullName]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('username@users.com') FOR [LoginName]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('*********') FOR [Password]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((101)) FOR [UserType]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((0)) FOR [LevelID]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((0)) FOR [ProfileID]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((0)) FOR [ManagerID]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((0)) FOR [DepartmentID]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((0)) FOR [LanguageID]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((0)) FOR [TruvaID]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((0)) FOR [EmployeeID]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('M') FOR [Gender]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('S') FOR [MaritalStatus]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [Details]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('{"brances":[], "companies":[], "hotels":[], "operators":[], "other":[]}') FOR [Grants]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('TR') FOR [LanguageCode]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [TerminalName]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [UserIDCode]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [PhoneNumber]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [EmailAddress]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [ContactName]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [ContactPhone]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [Title]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [Theme]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [Token]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [Notes]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [PersonIdCode]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((1)) FOR [Category]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((1)) FOR [Level]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((1)) FOR [Status]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((0)) FOR [IsBlackList]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((0)) FOR [IsExternal]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((0)) FOR [IsSpecial]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((0)) FOR [IsDefault]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((1653)) FOR [IconID]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((1)) FOR [Active]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((0)) FOR [CreatedBy]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('HVSERVER') FOR [CreatedTerminal]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT (getdate()) FOR [CreatedAt]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ((0)) FOR [UpdatedBy]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT ('') FOR [UpdatedTerminal]
GO

ALTER TABLE [system].[Users] ADD  DEFAULT (getdate()) FOR [UpdatedAt]
GO

