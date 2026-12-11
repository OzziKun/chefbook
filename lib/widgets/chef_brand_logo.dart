import 'package:material_ui/material_ui.dart';

/// Фирменный скруглённый логотип ChefBook с плавным фолбэком в тестах
class ChefBrandLogo extends StatelessWidget {
  final double size;
  final double borderRadius;

  const ChefBrandLogo({
    super.key,
    this.size = 48,
    this.borderRadius = 13,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          'assets/images/chefbook_logo.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: (size * 3).round(),
          errorBuilder: (_, _, _) => Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF06A3E), Color(0xFFC8431B)],
              ),
            ),
            child: Icon(
              Icons.menu_book_rounded,
              color: Colors.white,
              size: size * 0.54,
            ),
          ),
        ),
      ),
    );
  }
}
