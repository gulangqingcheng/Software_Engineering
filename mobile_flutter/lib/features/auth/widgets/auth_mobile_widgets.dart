import 'package:flutter/material.dart';

class AuthMobileColors {
  static const Color bgTop = Color(0xFFF7FBFF);
  static const Color text = Color(0xFF102247);
  static const Color muted = Color(0xFF8793AA);
  static const Color border = Color(0xFFDCE6F5);
  static const Color primary = Color(0xFF4F73F6);

  static const LinearGradient pageGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFFF7FBFF), Color(0xFFF8FAFF), Color(0xFFFFF8F4)],
  );

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: <Color>[Color(0xFF5D63FF), Color(0xFF2D9DF4), Color(0xFF28D2D3)],
  );
}

class AuthMobilePage extends StatelessWidget {
  const AuthMobilePage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.form,
    this.compact = false,
  });

  final String title;
  final String subtitle;
  final Widget form;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = media.size;
    final illustrationHeight = (size.height * (compact ? 0.18 : 0.24))
        .clamp(compact ? 130.0 : 160.0, compact ? 190.0 : 260.0)
        .toDouble();

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AuthMobileColors.bgTop,
      body: Stack(
        children: <Widget>[
          const Positioned.fill(child: _AuthBackgroundDecor()),
          SafeArea(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                24,
                compact ? 14 : 22,
                24,
                24 + media.padding.bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      size.height -
                      media.padding.top -
                      media.padding.bottom -
                      48,
                ),
                child: Column(
                  children: <Widget>[
                    _BrandHeader(
                      title: title,
                      subtitle: subtitle,
                      compact: compact,
                    ),
                    SizedBox(height: compact ? 12 : 18),
                    Image.asset(
                      'assets/images/login-illustration.png',
                      height: illustrationHeight,
                      fit: BoxFit.contain,
                    ),
                    SizedBox(height: compact ? 4 : 10),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.fromLTRB(
                        22,
                        compact ? 22 : 26,
                        22,
                        compact ? 22 : 26,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x142B5B96),
                            blurRadius: 36,
                            offset: Offset(0, 16),
                          ),
                        ],
                      ),
                      child: form,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({
    required this.title,
    required this.subtitle,
    required this.compact,
  });

  final String title;
  final String subtitle;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Container(
          width: compact ? 50 : 56,
          height: compact ? 50 : 56,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(17),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x3321B8D2),
                blurRadius: 18,
                offset: Offset(0, 8),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
          ),
        ),
        SizedBox(height: compact ? 14 : 18),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AuthMobileColors.text,
            fontSize: compact ? 28 : 32,
            height: 1.1,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const _SubtitleLine(),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AuthMobileColors.muted,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            const _SubtitleLine(reverse: true),
          ],
        ),
      ],
    );
  }
}

class _SubtitleLine extends StatelessWidget {
  const _SubtitleLine({this.reverse = false});

  final bool reverse;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: reverse ? Alignment.centerRight : Alignment.centerLeft,
          end: reverse ? Alignment.centerLeft : Alignment.centerRight,
          colors: const <Color>[Colors.transparent, Color(0xFFB8C4DB)],
        ),
      ),
    );
  }
}

class _AuthBackgroundDecor extends StatelessWidget {
  const _AuthBackgroundDecor();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AuthMobileColors.pageGradient),
      child: const Stack(
        children: <Widget>[
          Positioned(
            left: -92,
            bottom: -80,
            child: _SoftCircle(
              size: 210,
              colors: <Color>[Color(0xFFE1F1FF), Color(0xFFD8F5EE)],
            ),
          ),
          Positioned(
            right: -80,
            top: -72,
            child: _SoftCircle(
              size: 210,
              colors: <Color>[Color(0xFFD9F4EF), Color(0xFFF0FAFF)],
            ),
          ),
          Positioned(
            right: -90,
            bottom: -72,
            child: _SoftCircle(
              size: 220,
              colors: <Color>[Color(0xFFFFE1D4), Color(0xFFF5DDFF)],
            ),
          ),
          Positioned(left: 28, top: 72, child: _DotPattern()),
          Positioned(right: 86, bottom: 92, child: _DotPattern()),
        ],
      ),
    );
  }
}

class _SoftCircle extends StatelessWidget {
  const _SoftCircle({required this.size, required this.colors});

  final double size;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.58,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(colors: colors),
        ),
      ),
    );
  }
}

class _DotPattern extends StatelessWidget {
  const _DotPattern();

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.24,
      child: SizedBox(
        width: 92,
        height: 92,
        child: Wrap(
          spacing: 11,
          runSpacing: 11,
          children: List<Widget>.generate(
            25,
            (_) => Container(
              width: 4,
              height: 4,
              decoration: const BoxDecoration(
                color: Color(0xFFA9B8FF),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthInputField extends StatelessWidget {
  const AuthInputField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.icon,
    this.keyboardType,
    this.obscureText = false,
    this.suffixIcon,
    this.validator,
    this.textInputAction,
    this.onFieldSubmitted,
  });

  final TextEditingController controller;
  final String hintText;
  final IconData icon;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      validator: validator,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      style: const TextStyle(
        color: AuthMobileColors.text,
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(
          color: Color(0xFFA7B2C6),
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
        prefixIcon: Icon(icon, color: Color(0xFF97A4BA), size: 21),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.92),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AuthMobileColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFF82A9FF), width: 1.2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFFFF6B6B)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFFFF6B6B), width: 1.2),
        ),
      ),
    );
  }
}

class AuthGradientButton extends StatelessWidget {
  const AuthGradientButton({
    super.key,
    required this.text,
    required this.loading,
    required this.onPressed,
  });

  final String text;
  final bool loading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null || loading;

    return SizedBox(
      width: double.infinity,
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: disabled ? null : AuthMobileColors.primaryGradient,
          color: disabled ? const Color(0xFFCBD5E1) : null,
          borderRadius: BorderRadius.circular(18),
          boxShadow: disabled
              ? const <BoxShadow>[]
              : const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x303277EB),
                    blurRadius: 22,
                    offset: Offset(0, 10),
                  ),
                ],
        ),
        child: FilledButton(
          onPressed: disabled ? null : onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          child: loading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.4,
                  ),
                )
              : Text(
                  text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
                ),
        ),
      ),
    );
  }
}

class AuthFooterSwitch extends StatelessWidget {
  const AuthFooterSwitch({
    super.key,
    required this.normalText,
    required this.actionText,
    required this.onTap,
  });

  final String normalText;
  final String actionText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(
          normalText,
          style: const TextStyle(
            color: AuthMobileColors.text,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: onTap,
          child: Text(
            actionText,
            style: const TextStyle(
              color: AuthMobileColors.primary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}
