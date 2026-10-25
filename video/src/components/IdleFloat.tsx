/**
 * IdleFloat – gentle frame-driven breathing/bob animation.
 * Math.sin keeps it in sync with Remotion's frame clock.
 * Must render a real div (not display:contents) so transform works.
 */
import React from "react";
import { useCurrentFrame } from "remotion";

interface IdleFloatProps {
  children: React.ReactNode;
  /** Vertical amplitude in px (default 6) */
  amplitude?: number;
  /** Period in seconds (default 3) */
  periodSeconds?: number;
  /** Phase offset in seconds — desync multiple phones (default 0) */
  delay?: number;
  /** Rotation amplitude in degrees (default 0.5) */
  rotationAmplitude?: number;
  style?: React.CSSProperties;
}

const FPS = 30;

export const IdleFloat: React.FC<IdleFloatProps> = ({
  children,
  amplitude = 6,
  periodSeconds = 3,
  delay = 0,
  rotationAmplitude = 0.5,
  style,
}) => {
  const frame = useCurrentFrame();
  const t = ((frame / FPS) + delay) * ((2 * Math.PI) / periodSeconds);
  const translateY = Math.sin(t) * amplitude;
  const rotate = Math.sin(t * 0.7) * rotationAmplitude;

  return (
    <div
      style={{
        display: "flex",
        alignItems: "center",
        justifyContent: "center",
        transform: `translateY(${translateY}px) rotate(${rotate}deg)`,
        ...style,
      }}
    >
      {children}
    </div>
  );
};
