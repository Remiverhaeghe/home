import 'package:flutter/material.dart';

/// Texte d'aide long : deux lignes d'abord, tout le texte au toucher, pour ne pas manger l'écran.
/// Le texte entier reste dans l'arbre, donc lu en entier par un lecteur d'écran. À ne pas mettre
/// dans une ligne déjà tactile (le toucher y serait avalé).
class ExpandableText extends StatefulWidget {
  const ExpandableText(this.text, {super.key, this.style, this.textAlign, this.collapsedLines = 2});

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int collapsedLines;

  @override
  State<ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<ExpandableText> {
  var _open = false;

  @override
  Widget build(BuildContext pContext) => InkWell(
    onTap: () => setState(() => _open = !_open),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.text,
          style: widget.style,
          textAlign: widget.textAlign,
          maxLines: _open ? null : widget.collapsedLines,
          overflow: _open ? TextOverflow.visible : TextOverflow.ellipsis,
        ),
        Icon(_open ? Icons.expand_less : Icons.expand_more, size: 18),
      ],
    ),
  );
}
