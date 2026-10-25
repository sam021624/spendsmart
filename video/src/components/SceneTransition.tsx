/**
 * SceneTransition – overlay that fades/wipes OUT at the end of a scene.
 * Place it inside a scene's AbsoluteFill. It reads durationInFrames from
 * useVideoConfig() to time itself relative to scene end.
 */
import React from "react";
import {
  AbsoluteFill,
  interpolate,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";

type TransitionType = "fade" | "slide-left" | "scale-up";

interface SceneTransitionProps {
  type?: TransitionType;
  /** How many frames the exit takes (default 15) */
  durationFrames?: number;
  /** Colour of the fade/wipe overlay (default #000) */
  color?: string;
}

export const SceneTransition: React.FC<SceneTransitionProps> = ({
  type = "fade",
  durationFrames = 15,
  color = "#000",
}) => {
  const frame = useCurrentFrame();
  const { durationInFrames } = useVideoConfig();

  // The exit begins `durationFrames` frames before the scene ends.
  const exitStart = durationInFrames - durationFrames;
  const t = Math.max(0, frame - exitStart);

  let style: React.CSSProperties = { position: "absolute", inset: 0, zIndex: 100 };

  if (type === "fade") {
    const opacity = interpolate(t, [0, durationFrames], [0, 1], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    });
    style = { ...style, background: color, opacity };
  } else if (type === "slide-left") {
    const slideFrames = Math.min(durationFrames, 12);
    const tx = interpolate(t, [0, slideFrames], [0, -100], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    });
    style = {
      ...style,
      background: color,
      // Only becomes visible when tx has moved past 0
      opacity: t > 0 ? 1 : 0,
      transform: `translateX(${tx}%)`,
    };
  } else if (type === "scale-up") {
    const opacity = interpolate(t, [0, durationFrames], [0, 1], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    });
    const scale = interpolate(t, [0, durationFrames], [1, 1.08], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    });
    style = {
      ...style,
      background: color,
      opacity,
      transform: `scale(${scale})`,
    };
  }

  return <AbsoluteFill style={style} />;
};
