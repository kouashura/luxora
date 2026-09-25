# LUXORA — Design System

> UI kit premium dark, coherent, testable.

## 1. Couleurs (LuxoraColors)

| Role | Token | Valeur |
|---|---|---|
| Fond principal | obsidian | #0A0A0B |
| Surface elevee | graphite | #1A1A1C |
| Surface intermediaire | charcoal | #242426 |
| Accent signature | champagne | #C9A961 |
| Texte principal | textPrimary | #F5F5F0 |
| Texte secondaire | textSecondary | #A8A8A3 |
| Texte tertiaire | textTertiary | #6E6E6A |
| Separateurs | divider | #2A2A2C |
| Succes | success | #5FB878 |
| Erreur | error | #E85A5A |

Regle : ne jamais coder une couleur en dur. Toujours via LuxoraColors.

## 2. Typographie (LuxoraTextStyles)

| Token | Usage |
|---|---|
| displayMedium | Titres de page (32 px) |
| titleLarge | Titres de section (22 px) |
| titleMedium | Titres de carte (18 px) |
| labelLarge | Labels (14 px) |
| bodyMedium | Texte courant (14 px) |
| bodySmall | Texte secondaire (12 px) |
| caption | Metadonnees (10 px) |
| overline | Etiquettes dorees (10 px) |

## 3. Espacements (LuxoraSpacing)

xs=4, sm=8, md=12, lg=16, xl=24, xxl=32, xxxl=48.

## 4. Rayons (LuxoraRadii)

brSm=8, brMd=12, brLg=16, brXl=24, brPill=999.

## 5. Composants

- Boutons : LuxoraPrimaryButton, LuxoraGhostButton, LuxoraTextButton, LuxoraIconButton
- Inputs : LuxoraTextField, LuxoraCodeField, LuxoraDropdown
- Cartes : LuxoraCard, LuxoraSheet, LuxoraSection
- Feedback : LuxoraSnackbar, LuxoraDialog, LuxoraToast, ErrorView
- Loaders : LuxoraLoader, LuxoraShimmer
- Navigation : LuxoraAppBar, LuxoraBottomNav
- Media : LuxoraAvatar, LuxoraMap

## 6. Layouts

LuxoraScaffold :
- scrollable: true par defaut
- applyPadding: true (24 px horizontal)
- resizeToAvoidBottomInset: true

Regle : jamais d'Expanded dans un body scrollable.

## 7. Conventions

- Un composant = un fichier dans design_system/components/
- Prefixe Luxora obligatoire
- Padding via LuxoraSpacing
- Couleur via LuxoraColors
- Texte via LuxoraTextStyles
- Pas de TextStyle inline

*Derniere mise a jour : septembre 2026*
