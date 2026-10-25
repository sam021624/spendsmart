/**
 * PhoneBezel – realistic iPhone 16 Pro CSS bezel wrapping React mock screens.
 * Uses the same 390×844 logical size that mock screens are built on.
 */
import React from "react";

interface PhoneBezelProps {
  children: React.ReactNode;
  /** Scale applied to the whole phone (default 1) */
  scale?: number;
  /** rotateY perspective tilt in degrees (default -8) */
  tiltY?: number;
  /** rotateX perspective tilt in degrees (default 3) */
  tiltX?: number;
  /** Additional outer transform string (for entrance animations) */
  extraTransform?: string;
  /** Outer opacity */
  opacity?: number;
}

// iPhone logical screen dimensions
const SCREEN_W = 390;
const SCREEN_H = 844;
// Bezel thickness
const BEZEL = 12;
// Full phone dimensions including bezel
const PHONE_W = SCREEN_W + BEZEL * 2;
const PHONE_H = SCREEN_H + BEZEL * 2 + 50; // +50 for dynamic island area at top

export const PhoneBezel: React.FC<PhoneBezelProps> = ({
  children,
  scale = 1,
  tiltY = -8,
  tiltX = 3,
  extraTransform = "",
  opacity = 1,
}) => {
  const outerTransform = [
    `perspective(1000px)`,
    `rotateY(${tiltY}deg)`,
    `rotateX(${tiltX}deg)`,
    `scale(${scale})`,
    extraTransform,
  ]
    .filter(Boolean)
    .join(" ");

  return (
    <div
      style={{
        width: PHONE_W,
        height: PHONE_H,
        transform: outerTransform,
        transformOrigin: "center center",
        opacity,
        position: "relative",
        flexShrink: 0,
      }}
    >
      {/* Main bezel body */}
      <div
        style={{
          width: PHONE_W,
          height: PHONE_H,
          borderRadius: 50,
          background: "linear-gradient(160deg, #2a2a2e 0%, #1a1a1c 40%, #0d0d0e 100%)",
          boxShadow:
            "0 40px 120px rgba(0,0,0,0.55), 0 8px 32px rgba(0,0,0,0.3), inset 0 1px 0 rgba(255,255,255,0.12), inset 0 -1px 0 rgba(0,0,0,0.5)",
          position: "relative",
          overflow: "visible",
        }}
      >
        {/* Side buttons – volume up */}
        <div style={{ position: "absolute", left: -4, top: 100, width: 4, height: 32, background: "#3a3a3e", borderRadius: "2px 0 0 2px" }} />
        {/* Side buttons – volume down */}
        <div style={{ position: "absolute", left: -4, top: 142, width: 4, height: 32, background: "#3a3a3e", borderRadius: "2px 0 0 2px" }} />
        {/* Side buttons – power */}
        <div style={{ position: "absolute", right: -4, top: 120, width: 4, height: 50, background: "#3a3a3e", borderRadius: "0 2px 2px 0" }} />
        {/* Mute switch */}
        <div style={{ position: "absolute", left: -4, top: 72, width: 4, height: 22, background: "#3a3a3e", borderRadius: "2px 0 0 2px" }} />

        {/* Inner screen area */}
        <div
          style={{
            position: "absolute",
            top: BEZEL + 26, // offset for Dynamic Island area
            left: BEZEL,
            width: SCREEN_W,
            height: SCREEN_H,
            borderRadius: 40,
            overflow: "hidden",
            background: "#000",
          }}
        >
          {/* Scale the 390×844 mock to fit the screen area exactly */}
          <div
            style={{
              width: SCREEN_W,
              height: SCREEN_H,
              transformOrigin: "top left",
            }}
          >
            {children}
          </div>
        </div>

        {/* Dynamic Island pill */}
        <div
          style={{
            position: "absolute",
            top: BEZEL + 6,
            left: "50%",
            transform: "translateX(-50%)",
            width: 120,
            height: 34,
            borderRadius: 17,
            background: "#000",
            zIndex: 10,
          }}
        />

        {/* Screen highlight / reflection */}
        <div
          style={{
            position: "absolute",
            top: BEZEL + 26,
            left: BEZEL,
            width: SCREEN_W,
            height: SCREEN_H / 3,
            borderRadius: "40px 40px 0 0",
            background: "linear-gradient(180deg, rgba(255,255,255,0.06) 0%, rgba(255,255,255,0) 100%)",
            pointerEvents: "none",
            zIndex: 5,
          }}
        />
      </div>
    </div>
  );
};
