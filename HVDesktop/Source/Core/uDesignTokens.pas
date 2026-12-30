unit uDesignTokens;

// ÜRETİLEN DOSYA: elle düzenlemeyin. Kaynak Design\tokens.json; yeniden üretmek için
// python Design\gen_design_tokens.py. HVTests (TestDesignTokens) JSON ile bu birimin aynı olduğunu denetler.
// Ölçüler 96 dpi pikseldir; formlar ScalePx / MulDiv(..., CurrentPPI, 96) ile ölçekler.

interface

uses
  System.UITypes;

const
  C_TOKEN_COLOR_SURFACE_PANE                    = TColor($00F3F3F3);  // #F3F3F3
  C_TOKEN_COLOR_SURFACE_PANE_DARK               = TColor($00202020);  // #202020
  C_TOKEN_COLOR_SURFACE_HOVER                   = TColor($00EAEAEA);  // #EAEAEA
  C_TOKEN_COLOR_SURFACE_HOVER_DARK              = TColor($002D2D2D);  // #2D2D2D
  C_TOKEN_COLOR_SURFACE_SELECTED                = TColor($00E4E4E4);  // #E4E4E4
  C_TOKEN_COLOR_SURFACE_SELECTED_DARK           = TColor($00353535);  // #353535
  C_TOKEN_COLOR_SURFACE_CONTENT                 = TColor($00FBFBFB);  // #FBFBFB
  C_TOKEN_COLOR_SURFACE_CONTENT_DARK            = TColor($00272727);  // #272727
  C_TOKEN_COLOR_SURFACE_CARD                    = TColor($00FFFFFF);  // #FFFFFF
  C_TOKEN_COLOR_SURFACE_CARD_DARK               = TColor($002B2B2B);  // #2B2B2B
  C_TOKEN_COLOR_SURFACE_MUTED                   = TColor($00F5F5F5);  // #F5F5F5
  C_TOKEN_COLOR_SURFACE_MUTED_DARK              = TColor($001F1F1F);  // #1F1F1F
  C_TOKEN_COLOR_BORDER_DEFAULT                  = TColor($00E5E5E5);  // #E5E5E5
  C_TOKEN_COLOR_BORDER_DEFAULT_DARK             = TColor($003A3A3A);  // #3A3A3A
  C_TOKEN_COLOR_TEXT_PRIMARY                    = TColor($001A1A1A);  // #1A1A1A
  C_TOKEN_COLOR_TEXT_PRIMARY_DARK               = TColor($00FFFFFF);  // #FFFFFF
  C_TOKEN_COLOR_TEXT_SECONDARY                  = TColor($005C5C5C);  // #5C5C5C
  C_TOKEN_COLOR_TEXT_SECONDARY_DARK             = TColor($00C5C5C5);  // #C5C5C5
  C_TOKEN_COLOR_TEXT_DISABLED                   = TColor($00A0A0A0);  // #A0A0A0
  C_TOKEN_COLOR_TEXT_DISABLED_DARK              = TColor($005D5D5D);  // #5D5D5D
  C_TOKEN_COLOR_TEXT_ON_ACCENT                  = TColor($00FFFFFF);  // #FFFFFF
  C_TOKEN_COLOR_TEXT_ON_ACCENT_DARK             = TColor($00000000);  // #000000
  C_TOKEN_COLOR_ACCENT_DEFAULT                  = TColor($00E36816);  // #1668E3
  C_TOKEN_COLOR_ACCENT_DEFAULT_DARK             = TColor($00FFA86A);  // #6AA8FF
  C_TOKEN_COLOR_ACCENT_SUBTLE                   = TColor($00FCECE1);  // #E1ECFC
  C_TOKEN_COLOR_ACCENT_SUBTLE_DARK              = TColor($005F3A1E);  // #1E3A5F
  C_TOKEN_COLOR_ACCENT_BUBBLE                   = TColor($00FDEADC);  // #DCEAFD
  C_TOKEN_COLOR_ACCENT_BUBBLE_DARK              = TColor($005C3A0F);  // #0F3A5C
  C_TOKEN_COLOR_BRAND_PRIMARY                   = TColor($00E36816);  // #1668E3
  C_TOKEN_COLOR_BRAND_PRIMARY_DARK              = TColor($00FFA86A);  // #6AA8FF
  C_TOKEN_COLOR_BRAND_SECONDARY                 = TColor($00C4B400);  // #00B4C4
  C_TOKEN_COLOR_BRAND_SECONDARY_DARK            = TColor($00DCD03F);  // #3FD0DC
  C_TOKEN_COLOR_BRAND_HIGHLIGHT                 = TColor($003DC8FF);  // #FFC83D
  C_TOKEN_COLOR_BRAND_HIGHLIGHT_DARK            = TColor($003DC8FF);  // #FFC83D
  C_TOKEN_COLOR_BRAND_SURFACE                   = TColor($00FCF8F5);  // #F5F8FC
  C_TOKEN_COLOR_BRAND_SURFACE_DARK              = TColor($0030221B);  // #1B2230
  C_TOKEN_COLOR_CHART_SERIES1                   = TColor($00E36816);  // #1668E3
  C_TOKEN_COLOR_CHART_SERIES1_DARK              = TColor($00E58739);  // #3987E5
  C_TOKEN_COLOR_CHART_SERIES2                   = TColor($003468EB);  // #EB6834
  C_TOKEN_COLOR_CHART_SERIES2_DARK              = TColor($002659D9);  // #D95926
  C_TOKEN_COLOR_STATUS_SUCCESS                  = TColor($000F7B0F);  // #0F7B0F
  C_TOKEN_COLOR_STATUS_SUCCESS_DARK             = TColor($005FCB6C);  // #6CCB5F
  C_TOKEN_COLOR_STATUS_SUCCESS_BACKGROUND       = TColor($00DDF6DF);  // #DFF6DD
  C_TOKEN_COLOR_STATUS_SUCCESS_BACKGROUND_DARK  = TColor($001B3D39);  // #393D1B
  C_TOKEN_COLOR_STATUS_CRITICAL                 = TColor($001C2BC4);  // #C42B1C
  C_TOKEN_COLOR_STATUS_CRITICAL_DARK            = TColor($00A499FF);  // #FF99A4
  C_TOKEN_COLOR_STATUS_CRITICAL_BACKGROUND      = TColor($00E9E7FD);  // #FDE7E9
  C_TOKEN_COLOR_STATUS_CRITICAL_BACKGROUND_DARK = TColor($00262744);  // #442726
  C_TOKEN_COLOR_STATUS_CAUTION                  = TColor($00005D9D);  // #9D5D00
  C_TOKEN_COLOR_STATUS_CAUTION_DARK             = TColor($0000E1FC);  // #FCE100
  C_TOKEN_COLOR_STATUS_CAUTION_BACKGROUND       = TColor($00CEF4FF);  // #FFF4CE
  C_TOKEN_COLOR_STATUS_CAUTION_BACKGROUND_DARK  = TColor($00193543);  // #433519
  C_TOKEN_COLOR_STATUS_NEUTRAL                  = TColor($008A8A8A);  // #8A8A8A
  C_TOKEN_COLOR_STATUS_NEUTRAL_DARK             = TColor($009D9D9D);  // #9D9D9D
  C_TOKEN_COLOR_STATUS_AVAILABLE                = TColor($0032CD32);  // #32CD32
  C_TOKEN_COLOR_STATUS_AVAILABLE_DARK           = TColor($005FCB6C);  // #6CCB5F
  C_TOKEN_COLOR_STATUS_STOPPED                  = TColor($003C3CDC);  // #DC3C3C
  C_TOKEN_COLOR_STATUS_STOPPED_DARK             = TColor($00A499FF);  // #FF99A4
  C_TOKEN_FONT_FAMILY_DESKTOP                   = 'Segoe UI Variable Text,Segoe UI';
  C_TOKEN_FONT_FAMILY_WEB                       = 'Segoe UI Variable Text,Segoe UI,system-ui,-apple-system,Roboto,sans-serif';
  C_TOKEN_FONT_FAMILY_ICON                      = 'Segoe Fluent Icons,Segoe MDL2 Assets';
  C_TOKEN_FONT_SIZE_CAPTION                     = 12;
  C_TOKEN_FONT_SIZE_BODY                        = 14;
  C_TOKEN_FONT_SIZE_SUBTITLE                    = 20;
  C_TOKEN_FONT_SIZE_TITLE                       = 28;
  C_TOKEN_FONT_WEIGHT_REGULAR                   = 400;
  C_TOKEN_FONT_WEIGHT_SEMIBOLD                  = 600;
  C_TOKEN_SPACE_XXS                             = 2;
  C_TOKEN_SPACE_XS                              = 4;
  C_TOKEN_SPACE_S                               = 8;
  C_TOKEN_SPACE_M                               = 12;
  C_TOKEN_SPACE_L                               = 16;
  C_TOKEN_SPACE_XL                              = 24;
  C_TOKEN_SPACE_XXL                             = 32;
  C_TOKEN_RADIUS_CONTROL                        = 4;
  C_TOKEN_RADIUS_OVERLAY                        = 8;
  C_TOKEN_DENSITY_COMPACT_ROW_HEIGHT            = 32;
  C_TOKEN_DENSITY_COMPACT_CONTROL_HEIGHT        = 28;
  C_TOKEN_DENSITY_COMFORTABLE_ROW_HEIGHT        = 42;
  C_TOKEN_DENSITY_COMFORTABLE_CONTROL_HEIGHT    = 32;

type
  TDesignToken = record
    Name: string;
    Value: string;
  end;

const
  C_TOKEN_TABLE: array[0..79] of TDesignToken = (
    (Name: 'color.surface.pane.light'; Value: '#F3F3F3'),
    (Name: 'color.surface.pane.dark'; Value: '#202020'),
    (Name: 'color.surface.hover.light'; Value: '#EAEAEA'),
    (Name: 'color.surface.hover.dark'; Value: '#2D2D2D'),
    (Name: 'color.surface.selected.light'; Value: '#E4E4E4'),
    (Name: 'color.surface.selected.dark'; Value: '#353535'),
    (Name: 'color.surface.content.light'; Value: '#FBFBFB'),
    (Name: 'color.surface.content.dark'; Value: '#272727'),
    (Name: 'color.surface.card.light'; Value: '#FFFFFF'),
    (Name: 'color.surface.card.dark'; Value: '#2B2B2B'),
    (Name: 'color.surface.muted.light'; Value: '#F5F5F5'),
    (Name: 'color.surface.muted.dark'; Value: '#1F1F1F'),
    (Name: 'color.border.default.light'; Value: '#E5E5E5'),
    (Name: 'color.border.default.dark'; Value: '#3A3A3A'),
    (Name: 'color.text.primary.light'; Value: '#1A1A1A'),
    (Name: 'color.text.primary.dark'; Value: '#FFFFFF'),
    (Name: 'color.text.secondary.light'; Value: '#5C5C5C'),
    (Name: 'color.text.secondary.dark'; Value: '#C5C5C5'),
    (Name: 'color.text.disabled.light'; Value: '#A0A0A0'),
    (Name: 'color.text.disabled.dark'; Value: '#5D5D5D'),
    (Name: 'color.text.onAccent.light'; Value: '#FFFFFF'),
    (Name: 'color.text.onAccent.dark'; Value: '#000000'),
    (Name: 'color.accent.default.light'; Value: '#1668E3'),
    (Name: 'color.accent.default.dark'; Value: '#6AA8FF'),
    (Name: 'color.accent.subtle.light'; Value: '#E1ECFC'),
    (Name: 'color.accent.subtle.dark'; Value: '#1E3A5F'),
    (Name: 'color.accent.bubble.light'; Value: '#DCEAFD'),
    (Name: 'color.accent.bubble.dark'; Value: '#0F3A5C'),
    (Name: 'color.brand.primary.light'; Value: '#1668E3'),
    (Name: 'color.brand.primary.dark'; Value: '#6AA8FF'),
    (Name: 'color.brand.secondary.light'; Value: '#00B4C4'),
    (Name: 'color.brand.secondary.dark'; Value: '#3FD0DC'),
    (Name: 'color.brand.highlight.light'; Value: '#FFC83D'),
    (Name: 'color.brand.highlight.dark'; Value: '#FFC83D'),
    (Name: 'color.brand.surface.light'; Value: '#F5F8FC'),
    (Name: 'color.brand.surface.dark'; Value: '#1B2230'),
    (Name: 'color.chart.series1.light'; Value: '#1668E3'),
    (Name: 'color.chart.series1.dark'; Value: '#3987E5'),
    (Name: 'color.chart.series2.light'; Value: '#EB6834'),
    (Name: 'color.chart.series2.dark'; Value: '#D95926'),
    (Name: 'color.status.success.light'; Value: '#0F7B0F'),
    (Name: 'color.status.success.dark'; Value: '#6CCB5F'),
    (Name: 'color.status.successBackground.light'; Value: '#DFF6DD'),
    (Name: 'color.status.successBackground.dark'; Value: '#393D1B'),
    (Name: 'color.status.critical.light'; Value: '#C42B1C'),
    (Name: 'color.status.critical.dark'; Value: '#FF99A4'),
    (Name: 'color.status.criticalBackground.light'; Value: '#FDE7E9'),
    (Name: 'color.status.criticalBackground.dark'; Value: '#442726'),
    (Name: 'color.status.caution.light'; Value: '#9D5D00'),
    (Name: 'color.status.caution.dark'; Value: '#FCE100'),
    (Name: 'color.status.cautionBackground.light'; Value: '#FFF4CE'),
    (Name: 'color.status.cautionBackground.dark'; Value: '#433519'),
    (Name: 'color.status.neutral.light'; Value: '#8A8A8A'),
    (Name: 'color.status.neutral.dark'; Value: '#9D9D9D'),
    (Name: 'color.status.available.light'; Value: '#32CD32'),
    (Name: 'color.status.available.dark'; Value: '#6CCB5F'),
    (Name: 'color.status.stopped.light'; Value: '#DC3C3C'),
    (Name: 'color.status.stopped.dark'; Value: '#FF99A4'),
    (Name: 'font.family.desktop'; Value: 'Segoe UI Variable Text,Segoe UI'),
    (Name: 'font.family.web'; Value: 'Segoe UI Variable Text,Segoe UI,system-ui,-apple-system,Roboto,sans-serif'),
    (Name: 'font.family.icon'; Value: 'Segoe Fluent Icons,Segoe MDL2 Assets'),
    (Name: 'font.size.caption'; Value: '12'),
    (Name: 'font.size.body'; Value: '14'),
    (Name: 'font.size.subtitle'; Value: '20'),
    (Name: 'font.size.title'; Value: '28'),
    (Name: 'font.weight.regular'; Value: '400'),
    (Name: 'font.weight.semibold'; Value: '600'),
    (Name: 'space.xxs'; Value: '2'),
    (Name: 'space.xs'; Value: '4'),
    (Name: 'space.s'; Value: '8'),
    (Name: 'space.m'; Value: '12'),
    (Name: 'space.l'; Value: '16'),
    (Name: 'space.xl'; Value: '24'),
    (Name: 'space.xxl'; Value: '32'),
    (Name: 'radius.control'; Value: '4'),
    (Name: 'radius.overlay'; Value: '8'),
    (Name: 'density.compact.rowHeight'; Value: '32'),
    (Name: 'density.compact.controlHeight'; Value: '28'),
    (Name: 'density.comfortable.rowHeight'; Value: '42'),
    (Name: 'density.comfortable.controlHeight'; Value: '32'));

implementation

end.
