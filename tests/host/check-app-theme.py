#!/usr/bin/env python3
"""Themes (app/Madeira/AppTheme.swift): Default is the app without a theme, text reads on every
theme, a theme's background is for dark mode only, and the picker works with a controller and VoiceOver.
"""
from pathlib import Path
import re, sys

root = Path(__file__).resolve().parents[2]
app = root / 'app/Madeira'
failures = 0


def check(condition, label):
    global failures
    print(('PASS: ' if condition else 'FAIL: ') + label)
    if not condition:
        failures += 1


def read(name):
    return (app / name).read_text(encoding='utf-8')


theme = read('AppTheme.swift')
look = read('NewLook.swift')
settings = read('SettingsPages.swift')
project = (app.parent / 'Madeira.xcodeproj/project.pbxproj').read_text(encoding='utf-8')
check(project.count('A1000F7E /* AppTheme.swift in Sources */') == 2 and
      project.count('A2000F7E /* AppTheme.swift */') == 3, 'AppTheme.swift is in the app target')

# Default
check('case standard = "default", madeira, midnight, ocean, sunset' in theme and 'case .standard: return nil' in theme, 'five themes; Default has no colors of its own')
check('static var accent: Color { current.tint ?? .accentColor }' in theme, "Default's accent is the system's")
left = [p.name for p in app.glob('*.swift') if p.name != 'AppTheme.swift' and re.search(r'(?<!//)\baccentColor\b', p.read_text(encoding='utf-8'))]
check(not left, 'every view asks the theme for the accent' + (f' (not: {left})' if left else ''))
check('.modifier(AppThemeRoot())' in read('MadeiraApp.swift') and '.tint(theme.tint)' in theme, "the theme's tint is at the app's root")


# Colors: WCAG contrast, 4.5:1 for text and 3:1 for the symbols on Settings' icons.
def light(rgb):
    parts = [(rgb >> s & 0xff) / 255 for s in (16, 8, 0)]
    r, g, b = (c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in parts)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    a, b = sorted((light(a), light(b)), reverse=True)
    return (a + 0.05) / (b + 0.05)


on = int(re.search(r'let on = 0x(\w+)', theme).group(1), 16)
palettes = re.findall(r'case \.(\w+):\s*return Palette\(accent: 0x(\w+), lightAccent: 0x(\w+), background: 0x(\w+),\s*'
                      r'glow: \[(.*?)\], play: \[(.*?)\],\s*icons: \[(.*?)\]\)', theme, re.S)
check([p[0] for p in palettes] == ['madeira', 'midnight', 'ocean', 'sunset'], 'four themes with colors')
row = 0x1c1c1e  # Apple's grouped row in dark mode
for name, *rest in palettes:
    accent, deep, page = (int(v, 16) for v in rest[:3])
    play, icons = ([int(v, 16) for v in part.replace('0x', '').split(', ')] for part in rest[4:])
    text = min(contrast(accent, page), contrast(accent, row), contrast(on, row), contrast(page, accent),
               contrast(deep, 0xffffff), contrast(deep, 0xf2f2f7), *(contrast(page, c) for c in play))
    check(text >= 4.5, f'{name}: text reads on the page, a row, the accent and Play ({text:.1f}:1 at the least)')
    symbol = min(contrast(0xffffff, c) for c in icons)
    check(symbol >= 3, f"{name}: Settings' symbols read on their squares ({symbol:.1f}:1 at the least)")

# Dark mode, Reduce Transparency
background = theme[theme.index('struct AppThemeBackground'):theme.index('// MARK: - Parts')]
check('if dark, let palette = AppTheme.current.palette' in background and 'let on = dark && AppTheme.current.palette != nil' in background,
      "a theme's background is for dark mode only")
check('if !reduceTransparency {' in background, 'no glow with Reduce Transparency')
pages = look[look.index('struct NewLookListPage'):look.index('private struct NewLookRefresh')]
check('.appThemeListBackground()' in pages and settings.count('.appThemeListBackground()') == 2
      and 'AppThemeBackground(plain: Color(uiColor: grouped ? .systemGroupedBackground : .systemBackground))' in look, 'the pages have it')
check('if !hasArt { AppThemeBackground(plain: .black) }' in read('LibraryHome.swift'), "the Library has it only without a game's art")

# Picker
picker = theme[theme.index('struct AppThemePicker'):theme.index('private struct AppThemeSwatch')]
appearance = settings[settings.index('private var appearance: some View {'):]
check(appearance.index('AppThemePicker()') < appearance.index('Toggle('), "the picker is Appearance's first row")
check('.padItem("ap-theme-" + theme.rawValue' in picker, 'a controller reaches each swatch')
check('.accessibilityLabel(L(theme.title))' in picker and '.isSelected' in picker, 'VoiceOver says the name and which one is picked')

print('check-app-theme: ' + ('FAIL' if failures else 'PASS'))
sys.exit(1 if failures else 0)
