import React from "react";
import { AbsoluteFill, interpolate, useCurrentFrame } from "remotion";

interface GradientBackgroundProps {
  /** 0 = deep green opener, 1 = light cream, 2 = dark navy */
  variant?: 0 | 1 | 2;
  /** Animate a slow subtle pan */
  animated?: boolean;
}

const GRADIENTS = {
  0: "linear-gradient(145deg, #1a4731 0%, #2d6a4f 45%, #1b3a2d 100%)",
  1: "linear-gradient(160deg, #f5f7f2 0%, #e8f0e5 50%, #f0f5ee 100%)",
  2: "linear-gradient(150deg, #0f1923 0%, #1a2535 50%, #0d1520 100%)",
} as const;

export const GradientBackground: React.FC<GradientBackgroundProps> = ({
  variant = 0,
  animated = true,
}) => {
  const frame = useCurrentFrame();
  const panY = animated
    ? interpolate(frame, [0, 300], [0, -20], { extrapolateRight: "clamp" })
    : 0;

  return (
    <AbsoluteFill
      style={{
        background: GRADIENTS[variant],
        transform: `translateY(${panY}px) scale(1.08)`,
        transformOrigin: "center center",
      }}
    />
  );
};
