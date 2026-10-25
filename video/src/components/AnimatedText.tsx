import React from "react";
import { interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";

interface AnimatedTextProps {
  children: React.ReactNode;
  delay?: number;
  style?: React.CSSProperties;
  direction?: "up" | "left" | "right";
}

export const AnimatedText: React.FC<AnimatedTextProps> = ({
  children,
  delay = 0,
  style,
  direction = "up",
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const entered = Math.max(0, frame - delay);

  const progress = spring({
    frame: entered,
    fps,
    config: { damping: 20, stiffness: 150, mass: 0.7 },
  });

  const translateY =
    direction === "up" ? interpolate(progress, [0, 1], [40, 0]) : 0;
  const translateX =
    direction === "left"
      ? interpolate(progress, [0, 1], [-60, 0])
      : direction === "right"
        ? interpolate(progress, [0, 1], [60, 0])
        : 0;
  const opacity = interpolate(progress, [0, 0.4], [0, 1], {
    extrapolateRight: "clamp",
  });

  return (
    <span
      style={{
        display: "inline-block",
        transform: `translateY(${translateY}px) translateX(${translateX}px)`,
        opacity,
        ...style,
      }}
    >
      {children}
    </span>
  );
};
