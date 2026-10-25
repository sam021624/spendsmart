/**
 * OutroScene – 120 frames (4 s @ 30 fps)
 *
 * Full dark-green radial background · 3 pulsing concentric rings · "S" badge ·
 * SpendSmart WordStagger · tagline · App Store pill · Filipino caption
 */
import React from "react";
import {
  AbsoluteFill,
  interpolate,
  spring,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";

const FONT = "system-ui, -apple-system, 'SF Pro Display', sans-serif";

// Pulsing concentric ring
const Ring: React.FC<{ size: number; delay: number; frame: number; fps: number }> = ({
  size, delay, frame, fps,
}) => {
  const t = (frame / fps) + delay;
  const scale = 1 + Math.sin(t * Math.PI * 1.2) * 0.075;
  const opacity = 0.12 + Math.sin(t * Math.PI * 1.2) * 0.05;
  return (
    <div
      style={{
        position: "absolute",
        width: size,
        height: size,
        borderRadius: "50%",
        border: "1.5px solid rgba(82,183,136,0.55)",
        background: "rgba(82,183,136,0.05)",
        transform: `scale(${scale})`,
        opacity,
        pointerEvents: "none",
      }}
    />
  );
};

// WordStagger inline (re-implemented here to avoid circular dep issues in this file)
const LetterStagger: React.FC<{ text: string; startDelay: number; frame: number; fps: number; style?: React.CSSProperties }> = ({
  text, startDelay, frame, fps, style = {},
}) => {
  const letters = text.split("");
  return (
    <span style={{ display: "inline-flex", ...style }}>
      {letters.map((ch, i) => {
        const entered = Math.max(0, frame - (startDelay + i * 2));
        const progress = spring({ frame: entered, fps, config: { damping: 20, stiffness: 200, mass: 0.6 } });
        const ty = interpolate(progress, [0, 1], [28, 0]);
        const op = interpolate(progress, [0, 0.4], [0, 1], { extrapolateRight: "clamp" });
        return (
          <span key={i} style={{ display: "inline-block", transform: `translateY(${ty}px)`, opacity: op }}>
            {ch === " " ? "\u00A0" : ch}
          </span>
        );
      })}
    </span>
  );
};

export const OutroScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // "S" badge
  const badgeProgress = spring({
    frame,
    fps,
    config: { damping: 14, stiffness: 140, mass: 0.8 },
  });
  const badgeScale = interpolate(badgeProgress, [0, 1], [0.3, 1]);
  const badgeOpacity = interpolate(badgeProgress, [0, 0.4], [0, 1], { extrapolateRight: "clamp" });

  // Tagline
  const tagOpacity = interpolate(frame, [35, 55], [0, 1], { extrapolateRight: "clamp" });
  const tagY = interpolate(
    spring({ frame: Math.max(0, frame - 35), fps, config: { damping: 20, stiffness: 140 } }),
    [0, 1],
    [24, 0],
  );

  // App Store badge
  const ctaProgress = spring({
    frame: Math.max(0, frame - 80),
    fps,
    config: { damping: 22, stiffness: 160 },
  });
  const ctaY = interpolate(ctaProgress, [0, 1], [30, 0]);
  const ctaOpacity = interpolate(ctaProgress, [0, 0.4], [0, 1], { extrapolateRight: "clamp" });

  // Filipino caption
  const captionOpacity = interpolate(frame, [100, 115], [0, 1], { extrapolateRight: "clamp" });

  return (
    <AbsoluteFill
      style={{
        background: "radial-gradient(ellipse at 50% 45%, #1a4731 0%, #0d2b1f 100%)",
        overflow: "hidden",
        flexDirection: "column",
        alignItems: "center",
        justifyContent: "center",
        gap: 0,
      }}
    >
      {/* Concentric rings */}
      <div style={{ position: "absolute", display: "flex", alignItems: "center", justifyContent: "center" }}>
        <Ring size={520} delay={0}   frame={frame} fps={fps} />
        <Ring size={380} delay={0.5} frame={frame} fps={fps} />
        <Ring size={240} delay={1.0} frame={frame} fps={fps} />
      </div>

      {/* S badge */}
      <div
        style={{
          width: 80,
          height: 80,
          borderRadius: 24,
          background: "#52b788",
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          fontSize: 44,
          fontWeight: 800,
          color: "#fff",
          fontFamily: FONT,
          transform: `scale(${badgeScale})`,
          opacity: badgeOpacity,
          boxShadow: "0 16px 48px rgba(82,183,136,0.5)",
          marginBottom: 24,
          flexShrink: 0,
          zIndex: 2,
        }}
      >
        S
      </div>

      {/* Wordmark */}
      <div style={{ zIndex: 2, marginBottom: 16, fontSize: 68, fontWeight: 800, color: "#fff", fontFamily: FONT, letterSpacing: -2, lineHeight: 1 }}>
        <LetterStagger text="SpendSmart" startDelay={12} frame={frame} fps={fps} />
      </div>

      {/* Tagline */}
      <div style={{ opacity: tagOpacity, transform: `translateY(${tagY}px)`, zIndex: 2, marginBottom: 40, textAlign: "center" }}>
        <div style={{ fontSize: 24, fontWeight: 400, color: "rgba(255,255,255,0.72)", fontFamily: FONT }}>
          Take control of your finances today.
        </div>
      </div>

      {/* App Store pill */}
      <div style={{ transform: `translateY(${ctaY}px)`, opacity: ctaOpacity, zIndex: 2, marginBottom: 24 }}>
        <div
          style={{
            background: "rgba(255,255,255,0.12)",
            border: "1.5px solid rgba(255,255,255,0.25)",
            borderRadius: 100,
            padding: "12px 32px",
            fontSize: 18,
            fontWeight: 600,
            color: "#fff",
            fontFamily: FONT,
            backdropFilter: "blur(8px)",
          }}
        >
          Available on iOS · Free
        </div>
      </div>

      {/* Filipino caption */}
      <div style={{ opacity: captionOpacity, zIndex: 2, textAlign: "center" }}>
        <div style={{ fontSize: 15, color: "rgba(255,255,255,0.45)", fontFamily: FONT, letterSpacing: 0.5 }}>
          Made for Filipino savers 🇵🇭
        </div>
      </div>
    </AbsoluteFill>
  );
};
