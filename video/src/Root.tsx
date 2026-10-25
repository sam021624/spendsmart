import React from "react";
import { Composition } from "remotion";
import { SpendSmartLaunch } from "./SpendSmartLaunch";

// Total: 150 + 180 + 150 + 180 + 150 + 120 = 930 frames
const TOTAL_FRAMES = 930;
const FPS = 30;

export const RemotionRoot: React.FC = () => (
  <>
    <Composition
      id="SpendSmartLaunch"
      component={SpendSmartLaunch}
      durationInFrames={TOTAL_FRAMES}
      fps={FPS}
      width={1920}
      height={1080}
      defaultProps={{}}
    />
  </>
);
