import 'package:flutter/material.dart';

import '../foundations/colors/luxora_colors.dart';

/// Scaffold signature LUXORA.
///
/// Par défaut, le body est enveloppé dans un `SingleChildScrollView`
/// pour éviter les overflows quand le clavier s'ouvre ou que l'écran
/// est petit. Passe [scrollable] à false si tu veux gérer toi-même
/// le scroll (ex : ListView, CustomScrollView).
class LuxoraScaffold extends StatelessWidget {
  const LuxoraScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.applyPadding = true,
    this.resizeToAvoidBottomInset = true,
    this.backgroundColor,
    this.scrollable = true,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final bool applyPadding;
  final bool resizeToAvoidBottomInset;
  final Color? backgroundColor;

  /// Si true (défaut), le body est scrollable automatiquement.
  /// Passe à false si tu utilises déjà un ListView / CustomScrollView.
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final padding = applyPadding
        ? const EdgeInsets.symmetric(horizontal: 24)
        : EdgeInsets.zero;

    return Container(
      color: backgroundColor ?? LuxoraColors.obsidian,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: appBar,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        bottomNavigationBar: bottomNavigationBar,
        floatingActionButton: floatingActionButton,
        body: SafeArea(
          child: scrollable
              ? LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      padding: padding,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight:
                              constraints.maxHeight - padding.vertical,
                        ),
                        child: IntrinsicHeight(child: body),
                      ),
                    );
                  },
                )
              : Padding(padding: padding, child: body),
        ),
      ),
    );
  }
}
