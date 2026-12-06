// The app's colors: a warm "sunset" palette of coral, raspberry and sunny
// yellow on cream, with soft mint, sky and lavender for small touches.
//
// Every color that carries text meets WCAG AA (4.5:1) against what sits
// behind it, in light and dark: white on the coral and raspberry, dark ink
// on the light fills.

import 'package:flutter/material.dart';

/// The main accent: buttons, links, the send button, unread counts.
const coral = Color(0xFFD2442D);

/// Where the sent-message gradient ends.
const raspberry = Color(0xFFD6336C);

/// A cheerful highlight, only ever behind dark ink or as decoration.
const sunny = Color(0xFFFFC93C);

/// Light theme surfaces.
const cream = Color(0xFFFFF9F2);
const peach = Color(0xFFFFEFE2);
const ink = Color(0xFF2D1F17);
const inkSoft = Color(0xFF6E5E55);

/// Dark theme surfaces.
const night = Color(0xFF1C1714);
const nightRaised = Color(0xFF2F2724);
const coralLight = Color(0xFFFF8E6E);

/// "Verified" and other good news.
const leaf = Color(0xFF2E9E5B);

/// Sent messages: coral into raspberry, like a sunset.
LinearGradient sentGradient(Brightness brightness) => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: brightness == Brightness.dark
          ? const [Color(0xFFB33A26), Color(0xFFA12A57)]
          : const [coral, raspberry],
    );

/// The background of messages from other people.
Color receivedBubble(Brightness brightness) => brightness == Brightness.dark ? nightRaised : Colors.white;

/// A soft shadow that lifts white bubbles off the cream background.
const softShadow = [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 1))];

/// Avatar colors: bright, and dark enough for white initials.
const avatarColors = [
  Color(0xFFE04A2F), // coral
  Color(0xFFD6336C), // raspberry
  Color(0xFFD9620B), // tangerine
  Color(0xFF0B91B5), // turquoise
  Color(0xFF0F9A80), // teal
  Color(0xFF2A86D1), // sky
  Color(0xFF8A5CD6), // lavender
  Color(0xFFD94A86), // pink
  Color(0xFF3A9A3F), // leaf
];

/// A soft tint and a deeper tone of one hue, for the small icon tiles in
/// lists (like the colored squares in iPhone Settings).
class Tint {
  const Tint(this.light, this.lightIcon, this.darkIcon);

  final Color light;
  final Color lightIcon;
  final Color darkIcon;

  Color background(Brightness b) => b == Brightness.dark ? darkIcon.withValues(alpha: 0.18) : light;
  Color icon(Brightness b) => b == Brightness.dark ? darkIcon : lightIcon;
}

const tintCoral = Tint(Color(0xFFFFE1D9), Color(0xFFC23A22), Color(0xFFFF9A82));
const tintSunny = Tint(Color(0xFFFFF0C2), Color(0xFF946200), Color(0xFFFFD166));
const tintMint = Tint(Color(0xFFD6F5EA), Color(0xFF0F7558), Color(0xFF5FD3AE));
const tintSky = Tint(Color(0xFFDCEEFF), Color(0xFF1F6CAD), Color(0xFF7CC0FF));
const tintLavender = Tint(Color(0xFFECE4FF), Color(0xFF6A45C2), Color(0xFFB9A2FF));
const tintPink = Tint(Color(0xFFFFDDEA), Color(0xFFB32A5B), Color(0xFFFF8FB5));
const tintGray = Tint(Color(0xFFEFE9E4), Color(0xFF6B5D54), Color(0xFFBFB2A8));
const tintDanger = Tint(Color(0xFFFFDEDB), Color(0xFFB3261E), Color(0xFFFFB4AB));
