import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shows a full technical GPU diagnostic (route, payload, raw response and
/// headers) as selectable monospace text with a "copy" button, so the exact
/// error is never truncated.
class GpuDiagnosticBox extends StatelessWidget {
  final String text;
  final Color textColor;
  final Color backgroundColor;
  final Color borderColor;
  final double maxHeight;

  const GpuDiagnosticBox({
    super.key,
    required this.text,
    this.textColor = const Color(0xFFB91C1C),
    this.backgroundColor = const Color(0x14FF0000),
    this.borderColor = const Color(0x4DFF0000),
    this.maxHeight = 360,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.error_outline, color: textColor, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Erro técnico (completo)',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: text));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Diagnóstico copiado.'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  }
                },
                icon: Icon(Icons.copy, size: 14, color: textColor),
                label: Text(
                  'Copiar',
                  style: TextStyle(color: textColor, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: SingleChildScrollView(
              child: SelectableText(
                text,
                style: TextStyle(
                  color: textColor,
                  fontSize: 11,
                  height: 1.4,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
