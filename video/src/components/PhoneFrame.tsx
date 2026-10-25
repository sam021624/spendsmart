import React from "react";
import {
  AbsoluteFill,
  Img,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";

interface PhoneFrameProps {
  /** Filename only (no path prefix) – e.g. "Simulator Screenshot - …png" */
  screenshotFile: string;
  /** Scale of the phone relative to the frame height (0–1, default 0.82) */
  scale?: number;
  /** Extra translateY offset in px */
  offsetY?: number;
  /** Delay the entrance spring by this many frames */
  delay?: number;
  /** If true the phone slides in from the right instead of bottom */
  fromRight?: boolean;
}

export const PhoneFrame: React.FC<PhoneFrameProps> = ({
  screenshotFile,
  scale = 0.82,
  offsetY = 0,
  delay = 0,
  fromRight = false,
}) => {
  const frame = useCurrentFrame();
  const { fps, height, width } = useVideoConfig();

  const entered = Math.max(0, frame - delay);

  const progress = spring({
    frame: entered,
    fps,
    config: { damping: 18, stiffness: 120, mass: 0.9 },
  });

  // iPhone 16 Plus native ratio: 1290 × 2796
  const PHONE_ASPECT = 1290 / 2796;
  const phoneH = height * scale;
  const phoneW = phoneH * PHONE_ASPECT;

  const translateY = fromRight
    ? 0
    : interpolate(progress, [0, 1], [height * 0.35, 0]);
  const translateX = fromRight
    ? interpolate(progress, [0, 1], [width * 0.6, 0])
    : 0;
  const opacity = interpolate(progress, [0, 0.3], [0, 1], {
    extrapolateRight: "clamp",
  });

  return (
    <AbsoluteFill
      style={{
        justifyContent: "center",
        alignItems: "center",
        pointerEvents: "none",
      }}
    >
      <div
        style={{
          width: phoneW,
          height: phoneH,
          transform: `translateY(${translateY + offsetY}px) translateX(${translateX}px)`,
          opacity,
          borderRadius: phoneH * 0.068,
          overflow: "hidden",
          boxShadow:
            "0 40px 120px rgba(0,0,0,0.45), 0 8px 32px rgba(0,0,0,0.25)",
          flexShrink: 0,
        }}
      >
        <Img
          src={staticFile(screenshotFile)}
          style={{ width: "100%", height: "100%", objectFit: "cover" }}
        />
      </div>
    </AbsoluteFill>
  );
};
