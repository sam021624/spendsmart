/**
 * FeatureScene – reusable chapter slide
 *
 * Layout: text block on one side, 1–3 stacked/fanned phone screens on the other.
 * Duration should be set per-chapter in the composition (typically 150–210 frames).
 */
import React from "react";
import {
  AbsoluteFill,
  interpolate,
  spring,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { AnimatedText } from "../components/AnimatedText";
import { GradientBackground } from "../components/GradientBackground";
import { PhoneFrame } from "../components/PhoneFrame";

interface FeatureSceneProps {
  title: string;
  subtitle: string;
  /** Up to 3 screenshot filenames */
  screenshots: string[];
  /** Which gradient variant to use */
  variant?: 0 | 1 | 2;
  /** Flip text/phone sides */
  flip?: boolean;
}

// Bullet feature tags shown below subtitle
const Tag: React.FC<{ children: React.ReactNode; delay: number }> = ({
  children,
  delay,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const progress = spring({
    frame: Math.max(0, frame - delay),
    fps,
    config: { damping: 22, stiffness: 160, mass: 0.6 },
  });
  const opacity = interpolate(progress, [0, 0.5], [0, 1], {
    extrapolateRight: "clamp",
  });
  const x = interpolate(progress, [0, 1], [-30, 0]);
  return (
    <div
      style={{
        display: "inline-flex",
        alignItems: "center",
        gap: 8,
        opacity,
        transform: `translateX(${x}px)`,
        background: "rgba(255,255,255,0.12)",
        borderRadius: 100,
        padding: "6px 16px",
        fontSize: 16,
        fontWeight: 500,
        color: "#ffffff",
        fontFamily: "system-ui, -apple-system, sans-serif",
        backdropFilter: "blur(4px)",
        border: "1px solid rgba(255,255,255,0.18)",
      }}
    >
      <span style={{ color: "#74c69d", fontSize: 18 }}>✓</span>
      {children}
    </div>
  );
};

export const FeatureScene: React.FC<FeatureSceneProps> = ({
  title,
  subtitle,
  screenshots,
  variant = 0,
  flip = false,
}) => {
  const frame = useCurrentFrame();
  const { width } = useVideoConfig();

  // Second/third phone transition: swap to next screenshot mid-scene
  const showSecond = frame > 55 && screenshots.length > 1;
  const showThird = frame > 100 && screenshots.length > 2;

  const textBlock = (
    <AbsoluteFill
      style={{
        justifyContent: "center",
        alignItems: flip ? "flex-end" : "flex-start",
        paddingLeft: flip ? 0 : 80,
        paddingRight: flip ? 80 : 0,
        flexDirection: "column",
        gap: 0,
      }}
    >
      {/* Title */}
      <AnimatedText
        delay={0}
        direction="up"
        style={{
          fontSize: 48,
          fontWeight: 800,
          color: "#ffffff",
          fontFamily: "system-ui, -apple-system, sans-serif",
          letterSpacing: -1,
          lineHeight: 1.15,
          maxWidth: 440,
          textAlign: flip ? "right" : "left",
        }}
      >
        {title}
      </AnimatedText>

      {/* Subtitle */}
      <AnimatedText
        delay={8}
        direction="up"
        style={{
          fontSize: 22,
          fontWeight: 400,
          color: "rgba(255,255,255,0.72)",
          fontFamily: "system-ui, -apple-system, sans-serif",
          marginTop: 14,
          maxWidth: 420,
          lineHeight: 1.5,
          textAlign: flip ? "right" : "left",
        }}
      >
        {subtitle}
      </AnimatedText>

      {/* Tags */}
      <div
        style={{
          display: "flex",
          flexWrap: "wrap",
          gap: 10,
          marginTop: 28,
          maxWidth: 450,
          flexDirection: flip ? "row-reverse" : "row",
        }}
      >
        {screenshots.slice(0, 3).map((_, i) => (
          <Tag key={i} delay={18 + i * 8}>
            {["Smart", "Fast", "Beautiful"][i] ?? "Powerful"}
          </Tag>
        ))}
      </div>
    </AbsoluteFill>
  );

  const phoneBlock = (
    <AbsoluteFill
      style={{
        justifyContent: "center",
        alignItems: flip ? "flex-start" : "flex-end",
        paddingLeft: flip ? 60 : 0,
        paddingRight: flip ? 0 : 60,
      }}
    >
      {/* Primary phone */}
      <PhoneFrame
        screenshotFile={
          showThird
            ? screenshots[2]
            : showSecond
              ? screenshots[1]
              : screenshots[0]
        }
        scale={0.72}
        delay={6}
      />
      {/* Ghost second phone slightly offset behind */}
      {screenshots.length > 1 && (
        <div
          style={{
            position: "absolute",
            opacity: interpolate(frame, [0, 30], [0, 0.35], {
              extrapolateRight: "clamp",
            }),
            transform: `translateX(${flip ? -55 : 55}px) translateY(28px) scale(0.88)`,
            pointerEvents: "none",
          }}
        >
          <PhoneFrame
            screenshotFile={screenshots[Math.min(1, screenshots.length - 1)]}
            scale={0.72}
            delay={20}
          />
        </div>
      )}
    </AbsoluteFill>
  );

  return (
    <AbsoluteFill style={{ overflow: "hidden" }}>
      <GradientBackground variant={variant} animated />
      {flip ? (
        <>
          {phoneBlock}
          {textBlock}
        </>
      ) : (
        <>
          {textBlock}
          {phoneBlock}
        </>
      )}
    </AbsoluteFill>
  );
};
