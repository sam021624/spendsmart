/**
 * WordStagger – splits text into words (or letters) and springs each in.
 * Returns a flex container of inline spans.
 */
import React from "react";
import { interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";

interface WordStaggerProps {
  children: string;
  /** Frame delay before the first token appears */
  startDelay?: number;
  /** Frames between each successive token */
  staggerFrames?: number;
  /** Split into individual letters instead of words */
  letterMode?: boolean;
  style?: React.CSSProperties;
  tokenStyle?: React.CSSProperties;
}

export const WordStagger: React.FC<WordStaggerProps> = ({
  children,
  startDelay = 0,
  staggerFrames = 4,
  letterMode = false,
  style,
  tokenStyle,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const tokens = letterMode
    ? children.split("")
    : children.split(" ");

  return (
    <span
      style={{
        display: "inline-flex",
        flexWrap: "wrap",
        gap: letterMode ? 0 : "0.25em",
        ...style,
      }}
    >
      {tokens.map((token, i) => {
        const tokenDelay = startDelay + i * staggerFrames;
        const entered = Math.max(0, frame - tokenDelay);
        const progress = spring({
          frame: entered,
          fps,
          config: { damping: 20, stiffness: 200, mass: 0.6 },
        });
        const translateY = interpolate(progress, [0, 1], [28, 0]);
        const opacity = interpolate(progress, [0, 0.4], [0, 1], {
          extrapolateRight: "clamp",
        });
        return (
          <span
            key={i}
            style={{
              display: "inline-block",
              transform: `translateY(${translateY}px)`,
              opacity,
              ...tokenStyle,
            }}
          >
            {token}
            {/* preserve space after each word in non-letter mode */}
            {!letterMode && i < tokens.length - 1 ? "\u00A0" : ""}
          </span>
        );
      })}
    </span>
  );
};
