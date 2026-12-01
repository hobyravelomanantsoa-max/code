import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Briques visuelles communes, reprises du prototype validé.

/// Carte bordée : titre, texte d'aide, contenu.
class ProtoCard extends StatelessWidget {
  const ProtoCard({super.key, this.title, this.text, required this.children});
  final String? title;
  final String? text;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 10, bottom: 2),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface2,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) Text(title!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            if (text != null) ...[
              const SizedBox(height: 4),
              Text(text!, style: TextStyle(color: AppColors.muted, fontSize: 14)),
            ],
            if (title != null || text != null) const SizedBox(height: 10),
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              children[i],
            ],
          ],
        ),
      );
}

/// Titre de section en petites capitales (comme les h4 du prototype).
class ProtoSection extends StatelessWidget {
  const ProtoSection(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 0),
        child: Text(
          title.toUpperCase(),
          style: TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.8),
        ),
      );
}

/// Champ avec son libellé au-dessus.
class ProtoField extends StatelessWidget {
  const ProtoField({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: TextStyle(color: AppColors.muted, fontSize: 13)),
          const SizedBox(height: 4),
          child,
        ],
      );
}

/// Liste déroulante dans une boîte, pleine largeur.
class ProtoSelect<T> extends StatelessWidget {
  const ProtoSelect({super.key, required this.value, required this.items, required this.onChanged});
  final T value;
  final Map<T, String> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.bg,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(14),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            isExpanded: true,
            borderRadius: BorderRadius.circular(12),
            items: [for (final e in items.entries) DropdownMenuItem<T>(value: e.key, child: Text(e.value))],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ),
      );
}

/// Ligne « libellé — réglage » des paramètres.
class ProtoSetRow extends StatelessWidget {
  const ProtoSetRow({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
            const SizedBox(width: 12),
            child,
          ],
        ),
      );
}

/// Bouton au contour rouge (actions sensibles).
class DangerButton extends StatelessWidget {
  const DangerButton({super.key, required this.label, this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.warn,
          side: BorderSide(color: AppColors.warn),
          minimumSize: const Size.fromHeight(48),
        ),
        child: Text(label),
      );
}

/// Bouton secondaire plein largeur (fond de surface, bordure).
class GhostButton extends StatelessWidget {
  const GhostButton({super.key, required this.label, this.icon, this.onPressed});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: onPressed,
        icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 20),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.bg,
          minimumSize: const Size.fromHeight(48),
        ),
      );
}
