/**
 * SpendSmartLaunch – main composition
 *
 * Total 930 frames @ 30 fps = 31 s
 *
 * Scene breakdown:
 *   0  – 149   IntroScene          (5 s)
 *   150 – 329  BudgetScene         (6 s)
 *   330 – 479  WalletScene         (5 s)
 *   480 – 659  AIScene             (6 s)
 *   660 – 809  InsightsScene       (5 s)
 *   810 – 929  OutroScene          (4 s)
 */
import React from "react";
import { AbsoluteFill, Series } from "remotion";
import { AIScene } from "./scenes/AIScene";
import { BudgetScene } from "./scenes/BudgetScene";
import { InsightsScene } from "./scenes/InsightsScene";
import { IntroScene } from "./scenes/IntroScene";
import { OutroScene } from "./scenes/OutroScene";
import { WalletScene } from "./scenes/WalletScene";

export const SpendSmartLaunch: React.FC = () => (
  <AbsoluteFill>
    <Series>
      {/* ── 0: Intro ───────────────────────────────── 150 frames */}
      <Series.Sequence durationInFrames={150}>
        <IntroScene />
      </Series.Sequence>

      {/* ── 1: Budget ──────────────────────────────── 180 frames */}
      <Series.Sequence durationInFrames={180}>
        <BudgetScene />
      </Series.Sequence>

      {/* ── 2: Wallets ─────────────────────────────── 150 frames */}
      <Series.Sequence durationInFrames={150}>
        <WalletScene />
      </Series.Sequence>

      {/* ── 3: AI Logger ───────────────────────────── 180 frames */}
      <Series.Sequence durationInFrames={180}>
        <AIScene />
      </Series.Sequence>

      {/* ── 4: Insights ────────────────────────────── 150 frames */}
      <Series.Sequence durationInFrames={150}>
        <InsightsScene />
      </Series.Sequence>

      {/* ── 5: Outro ───────────────────────────────── 120 frames */}
      <Series.Sequence durationInFrames={120}>
        <OutroScene />
      </Series.Sequence>
    </Series>
  </AbsoluteFill>
);
