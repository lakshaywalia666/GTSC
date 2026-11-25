import 'package:flutter/material.dart';

const paper = Color(0xfff8f7f3),
    forest = Color(0xff153d35),
    ink = Color(0xff1e332d),
    muted = Color(0xff7a8179),
    line = Color(0xffe2e3da),
    gold = Color(0xffaa8c55),
    tile = Color(0xffeeeee7);
Color hexColor(String value) =>
    Color(int.parse(value.replaceFirst('#', 'ff'), radix: 16));
String rupees(int paise) {
  final s = (paise / 100).round().toString();
  if (s.length <= 3) return '₹$s';
  final last = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '₹${parts.join(',')},$last';
}

String reportDateLabel(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '');
  if (date == null) return value?.toString() ?? '';
  return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
}

TextStyle display(double size, {Color color = ink}) => TextStyle(
  fontFamily: 'Cormorant',
  fontSize: size,
  fontWeight: FontWeight.w500,
  height: 1.04,
  letterSpacing: -.6,
  color: color,
);
Widget eyebrow(String text, {Color color = muted}) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Container(width: 19, height: 1, color: gold),
    const SizedBox(width: 9),
    Flexible(
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 8,
          letterSpacing: 1.8,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    ),
  ],
);

class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool secondary, busy;
  const PrimaryButton(
    this.text, {
    super.key,
    this.onPressed,
    this.secondary = false,
    this.busy = false,
  });
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: secondary ? Colors.transparent : forest,
        foregroundColor: secondary ? forest : Colors.white,
        side: BorderSide(color: secondary ? const Color(0xffbdc5b9) : forest),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
      ),
      onPressed: busy ? null : onPressed,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: 12),
          busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 1.5),
                )
              : const Icon(Icons.north_east, size: 18),
        ],
      ),
    ),
  );
}

InputDecoration field(String label, {String? hint}) => InputDecoration(
  labelText: label,
  hintText: hint,
  labelStyle: const TextStyle(fontSize: 12, color: muted),
  filled: true,
  fillColor: const Color(0xfffffefa),
  contentPadding: const EdgeInsets.all(16),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(3),
    borderSide: const BorderSide(color: line),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(3),
    borderSide: const BorderSide(color: line),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(3),
    borderSide: const BorderSide(color: forest),
  ),
);
void notice(BuildContext context, String message) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: forest,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

class QuietEmpty extends StatelessWidget {
  final String title, copy, action;
  final IconData icon;
  final VoidCallback onPressed;
  const QuietEmpty({
    super.key,
    required this.title,
    required this.copy,
    required this.action,
    required this.onPressed,
    this.icon = Icons.diamond_outlined,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(28),
    decoration: BoxDecoration(
      color: const Color(0xfff0f2e9),
      border: Border.all(color: line),
    ),
    child: Column(
      children: [
        Icon(icon, color: gold, size: 32),
        const SizedBox(height: 18),
        Text(title, style: display(29), textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Text(
          copy,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: muted, height: 1.8),
        ),
        const SizedBox(height: 24),
        PrimaryButton(action, onPressed: onPressed),
      ],
    ),
  );
}
