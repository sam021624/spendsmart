/**
 * AIScene – 180 frames (6 s @ 30 fps)
 *
 * Very dark background · purple-green glow · "AI Expense Logger" title ·
 * PhoneBezel(AILoggerScreen) from bottom · decorative floating chat bubbles
 */
import React from "react";
import {
  AbsoluteFill,
  interpolate,
  spring,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { IdleFloat } from "../components/IdleFloat";
import { PhoneBezel } from "../components/PhoneBezel";
import { SceneTransition } from "../components/SceneTransition";
import { WordStagger } from "../components/WordStagger";
import { AILoggerScreen } from "../mocks/AILoggerScreen";

const FONT = "system-ui, -apple-system, 'SF Pro Display', sans-serif";

interface FloatBubbleProps {
  text: string;
  isUser: boolean;
  delay: number;
  top: number;
  right: number;
  frame: number;
  fps: number;
}

const FloatBubble: React.FC<FloatBubbleProps> = ({
  text, isUser, delay, top, right, frame, fps,
}) => {
  const progress = spring({
    frame: Math.max(0, frame - delay),
    fps,
    config: { damping: 22, stiffness: 140, mass: 0.7 },
  });
  const tx = interpolate(progress, [0, 1], [120, 0]);
  const opacity = interpolate(progress, [0, 0.4], [0, 1], { extrapolateRight: "clamp" });

  const bob = Math.sin((frame / 30) * Math.PI * 0.7 + (isUser ? 0 : 1.2)) * 5;

  return (
    <div
      style={{
        position: "absolute",
        top,
        right,
        transform: `translateX(${tx}px) translateY(${bob}px)`,
        opacity,
        background: isUser
          ? "linear-gradient(135deg, #2d6a4f, #40916c)"
          : "rgba(30,37,48,0.92)",
        border: isUser ? "none" : "1px solid rgba(255,255,255,0.1)",
        borderRadius: isUser ? "20px 20px 4px 20px" : "20px 20px 20px 4px",
        padding: "14px 20px",
        maxWidth: 280,
        backdropFilter: "blur(8px)",
        boxShadow: "0 8px 32px rgba(0,0,0,0.4)",
        fontSize: 16,
        fontWeight: 500,
        color: "#fff",
        fontFamily: FONT,
        lineHeight: 1.5,
        zIndex: 5,
      }}
    >
      {text}
    </div>
  );
};

export const AIScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, height } = useVideoConfig();

  // Glow pulse
  const glowOpacity = 0.4 + Math.sin((frame / 30) * Math.PI * 0.8) * 0.1;

  // Phone from bottom
  const phoneProgress = spring({
    frame: Math.max(0, frame - 5),
    fps,
    config: { damping: 18, stiffness: 95, mass: 1.1 },
  });
  const phoneTy = interpolate(phoneProgress, [0, 1], [height * 0.5, 0]);
  const phoneOpacity = interpolate(phoneProgress, [0, 0.35], [0, 1], { extrapolateRight: "clamp" });

  // Sparkle icon
  const sparkleProgress = spring({ frame, fps, config: { damping: 16, stiffness: 200 } });
  const sparkleScale = interpolate(sparkleProgress, [0, 1], [0, 1]);

  // Title
  const titleOpacity = interpolate(frame, [5, 22], [0, 1], { extrapolateRight: "clamp" });

  // Subtitle
  const subOpacity = interpolate(frame, [30, 50], [0, 1], { extrapolateRight: "clamp" });
  const subY = interpolate(frame, [30, 50], [14, 0], { extrapolateRight: "clamp" });

  return (
    <AbsoluteFill
      style={{
        background: "#0a0f14",
        overflow: "hidden",
      }}
    >
      {/* Ambient glow behind phone */}
      <div
        style={{
          position: "absolute",
          right: "25%",
          top: "50%",
          transform: "translate(50%, -50%)",
          width: 600,
          height: 600,
          borderRadius: "50%",
          background: "radial-gradient(ellipse, rgba(91,33,182,0.35) 0%, rgba(45,106,79,0.2) 55%, transparent 75%)",
          opacity: glowOpacity,
          pointerEvents: "none",
        }}
      />

      {/* Phone (center-right) */}
      <div
        style={{
          position: "absolute",
          right: 80,
          top: 0,
          bottom: 0,
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
        }}
      >
        <div style={{ transform: `translateY(${phoneTy}px)`, opacity: phoneOpacity }}>
          <IdleFloat delay={0.8}>
            <PhoneBezel scale={0.55} tiltY={-6} tiltX={2}>
              <AILoggerScreen />
            </PhoneBezel>
          </IdleFloat>
        </div>
      </div>

      {/* Decorative floating chat bubbles */}
      <FloatBubble
        text='Spent ₱150 on lunch 🍔'
        isUser
        delay={35} top={220} right={520} frame={frame} fps={fps}
      />
      <FloatBubble
        text='Logged ✓  ₱150 · Food'
        isUser={false}
        delay={55} top={340} right={480} frame={frame} fps={fps}
      />
      <FloatBubble
        text='Grab ride ₱280 to work 🚗'
        isUser
        delay={75} top={460} right={510} frame={frame} fps={fps}
      />

      {/* Left text column */}
      <div
        style={{
          position: "absolute",
          left: 80,
          top: 0,
          bottom: 0,
          width: 600,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          gap: 0,
        }}
      >
        {/* Sparkle + Title */}
        <div style={{ display: "flex", alignItems: "center", gap: 14, marginBottom: 16, opacity: titleOpacity }}>
          <div
            style={{
              fontSize: 42,
              transform: `scale(${sparkleScale})`,
            }}
          >
            ✦
          </div>
          <div style={{ fontSize: 50, fontWeight: 800, color: "#fff", fontFamily: FONT, letterSpacing: -1.5, lineHeight: 1.1 }}>
            <WordStagger startDelay={8} staggerFrames={4}>
              AI Expense Logger
            </WordStagger>
          </div>
        </div>

        {/* Subtitle */}
        <div style={{ opacity: subOpacity, transform: `translateY(${subY}px)`, marginBottom: 32 }}>
          <div style={{ fontSize: 20, color: "rgba(255,255,255,0.6)", fontFamily: FONT, lineHeight: 1.6, maxWidth: 460 }}>
            Just describe your expense. AI does the rest.
          </div>
        </div>

        {/* Feature chips */}
        {[
          { label: "Natural language input", icon: "💬", delay: 45 },
          { label: "Auto-categorisation",    icon: "🏷️", delay: 58 },
          { label: "10 free AI credits",     icon: "⚡", delay: 71 },
        ].map(({ label, icon, delay }) => {
          const p = spring({
            frame: Math.max(0, frame - delay),
            fps,
            config: { damping: 22, stiffness: 180, mass: 0.7 },
          });
          return (
            <div
              key={label}
              style={{
                display: "inline-flex",
                alignItems: "center",
                gap: 10,
                marginBottom: 12,
                opacity: interpolate(p, [0, 0.5], [0, 1], { extrapolateRight: "clamp" }),
                transform: `translateX(${interpolate(p, [0, 1], [-20, 0])}px)`,
                background: "rgba(255,255,255,0.07)",
                border: "1px solid rgba(255,255,255,0.12)",
                borderRadius: 100,
                padding: "8px 18px",
                fontSize: 15,
                fontWeight: 500,
                color: "#e0e8ff",
                fontFamily: FONT,
              }}
            >
              <span>{icon}</span>
              {label}
            </div>
          );
        })}
      </div>

      <SceneTransition type="scale-up" durationFrames={15} color="#0a0f14" />
    </AbsoluteFill>
  );
};
