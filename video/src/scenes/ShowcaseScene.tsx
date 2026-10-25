/**
 * ShowcaseScene – 210 frames (7 s @ 30 fps)
 *
 * A 3-up grid of phones that carousel through screenshots,
 * overlaid on a near-white background.  Good for showing depth of features.
 */
import React from "react";
import {
  AbsoluteFill,
  interpolate,
  spring,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { GradientBackground } from "../components/GradientBackground";
import { PhoneFrame } from "../components/PhoneFrame";

interface ShowcaseCellProps {
  files: string[];
  delay: number;
  offsetX?: number;
  offsetY?: number;
  scale?: number;
}

const ShowcaseCell: React.FC<ShowcaseCellProps> = ({
  files,
  delay,
  offsetX = 0,
  offsetY = 0,
  scale = 0.52,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // Cycle through up to 3 screens at regular intervals
  const cycleLen = 60;
  const idx = Math.min(Math.floor(Math.max(0, frame - delay) / cycleLen), files.length - 1);
  const currentFile = files[idx];

  const crossFadeProgress = spring({
    frame: Math.max(0, (frame - delay) % cycleLen),
    fps,
    config: { damping: 30, stiffness: 200 },
  });
  const opacity = interpolate(crossFadeProgress, [0, 0.25], [0.5, 1], {
    extrapolateRight: "clamp",
  });

  return (
    <div
      style={{
        position: "absolute",
        transform: `translateX(${offsetX}px) translateY(${offsetY}px)`,
        opacity,
      }}
    >
      <PhoneFrame screenshotFile={currentFile} scale={scale} delay={delay} />
    </div>
  );
};

interface ShowcaseSceneProps {
  title: string;
  groups: string[][];
}

export const ShowcaseScene: React.FC<ShowcaseSceneProps> = ({
  title,
  groups,
}) => {
  const frame = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();

  const titleProgress = spring({
    frame,
    fps,
    config: { damping: 20, stiffness: 130 },
  });
  const titleY = interpolate(titleProgress, [0, 1], [-50, 0]);
  const titleOpacity = interpolate(frame, [0, 20], [0, 1], {
    extrapolateRight: "clamp",
  });

  // Cell layout: left, centre, right
  const spacing = width * 0.28;

  return (
    <AbsoluteFill style={{ overflow: "hidden" }}>
      <GradientBackground variant={2} animated />

      {/* Title banner */}
      <div
        style={{
          position: "absolute",
          top: 52,
          left: 0,
          right: 0,
          textAlign: "center",
          transform: `translateY(${titleY}px)`,
          opacity: titleOpacity,
          zIndex: 10,
        }}
      >
        <span
          style={{
            fontSize: 38,
            fontWeight: 800,
            color: "#ffffff",
            fontFamily: "system-ui, -apple-system, sans-serif",
            letterSpacing: -0.5,
          }}
        >
          {title}
        </span>
      </div>

      {/* Three-column phone grid */}
      <AbsoluteFill style={{ justifyContent: "center", alignItems: "center" }}>
        {groups.map((files, i) => {
          const offsets = [-spacing, 0, spacing];
          const yOffsets = [30, -10, 30];
          return (
            <ShowcaseCell
              key={i}
              files={files}
              delay={i * 15}
              offsetX={offsets[i] ?? 0}
              offsetY={yOffsets[i] ?? 0}
              scale={i === 1 ? 0.58 : 0.5}
            />
          );
        })}
      </AbsoluteFill>

      {/* Bottom glow line */}
      <div
        style={{
          position: "absolute",
          bottom: 0,
          left: 0,
          right: 0,
          height: 3,
          background:
            "linear-gradient(90deg, transparent, #52b788 30%, #74c69d 50%, #52b788 70%, transparent)",
          opacity: interpolate(frame, [30, 60], [0, 1], {
            extrapolateRight: "clamp",
          }),
        }}
      />
    </AbsoluteFill>
  );
};
