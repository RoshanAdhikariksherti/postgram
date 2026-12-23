import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Custom button widget that uses palette tokens.
class CustomButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isOutlined;
  final IconData? icon;
  final Color? color;
  final double height;

  const CustomButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.isOutlined = false,
    this.icon,
    this.color,
    this.height = 48,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final buttonColor = color ?? palette.brand;
    final outlinedColor = color ?? palette.brand;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
    );

    Widget buildButtonChild(Widget child, {Color? iconColor}) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: child,
            ),
          ),
        ],
      );
    }

    Widget buttonWidget;
    if (isOutlined) {
      buttonWidget = SizedBox(
        height: height,
        width: double.infinity,
        child: OutlinedButton(
          onPressed: isLoading ? null : onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: outlinedColor,
            side: BorderSide(color: outlinedColor),
            shape: shape,
          ),
          child: buildButtonChild(
            isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    text,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
          ),
        ),
      );
    } else {
      buttonWidget = SizedBox(
        height: height,
        width: double.infinity,
        child: ElevatedButton(
          onPressed: isLoading ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: buttonColor,
            foregroundColor: palette.onBrand,
            elevation: 0,
            shape: shape,
          ),
          child: buildButtonChild(
            isLoading
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(palette.onBrand),
                    ),
                  )
                : Text(
                    text,
                    style: TextStyle(
                      color: palette.onBrand,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
            iconColor: palette.onBrand,
          ),
        ),
      );
    }

    return buttonWidget;
  }
}
