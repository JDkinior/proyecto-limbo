import React from "react";
import { Audio } from "@remotion/media";
import {
  AbsoluteFill,
  Easing,
  Img,
  interpolate,
  Sequence,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";

const FONT_STACK = "system-ui, -apple-system, BlinkMacSystemFont, sans-serif";

const CameraViewfinderHUD: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const pulse = 0.5 + 0.5 * Math.sin((frame / fps) * Math.PI * 3);
  const seconds = Math.floor(frame / fps);
  const framesRemainder = frame % fps;
  const timecode = `00:00:${String(seconds).padStart(2, "0")}:${String(
    framesRemainder,
  ).padStart(2, "0")}`;

  const bracketOpacity = interpolate(frame, [0, 0.3 * fps], [0, 0.75], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const bracketScale = interpolate(frame, [0, 0.35 * fps], [1.06, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.bezier(0.16, 1, 0.3, 1),
  });

  return (
    <AbsoluteFill style={{ pointerEvents: "none" }}>
      {/* Corner Viewfinder Brackets */}
      <div
        style={{
          position: "absolute",
          inset: 36,
          opacity: bracketOpacity,
          scale: bracketScale,
        }}
      >
        {/* Top Left */}
        <div
          style={{
            position: "absolute",
            top: 0,
            left: 0,
            width: 44,
            height: 44,
            borderTop: "3px solid rgba(34, 211, 238, 0.7)",
            borderLeft: "3px solid rgba(34, 211, 238, 0.7)",
            borderTopLeftRadius: 6,
          }}
        />
        {/* Top Right */}
        <div
          style={{
            position: "absolute",
            top: 0,
            right: 0,
            width: 44,
            height: 44,
            borderTop: "3px solid rgba(34, 211, 238, 0.7)",
            borderRight: "3px solid rgba(34, 211, 238, 0.7)",
            borderTopRightRadius: 6,
          }}
        />
        {/* Bottom Left */}
        <div
          style={{
            position: "absolute",
            bottom: 0,
            left: 0,
            width: 44,
            height: 44,
            borderBottom: "3px solid rgba(168, 85, 247, 0.7)",
            borderLeft: "3px solid rgba(168, 85, 247, 0.7)",
            borderBottomLeftRadius: 6,
          }}
        />
        {/* Bottom Right */}
        <div
          style={{
            position: "absolute",
            bottom: 0,
            right: 0,
            width: 44,
            height: 44,
            borderBottom: "3px solid rgba(168, 85, 247, 0.7)",
            borderRight: "3px solid rgba(168, 85, 247, 0.7)",
            borderBottomRightRadius: 6,
          }}
        />
      </div>

      {/* Top Left REC Pill */}
      <div
        style={{
          position: "absolute",
          top: 58,
          left: 68,
          display: "flex",
          alignItems: "center",
          gap: 12,
          padding: "10px 20px",
          borderRadius: 999,
          backgroundColor: "rgba(9, 11, 16, 0.72)",
          border: "1px solid rgba(255, 255, 255, 0.16)",
          backdropFilter: "blur(8px)",
          opacity: interpolate(frame, [0, 0.35 * fps], [0, 1], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
          }),
        }}
      >
        <div
          style={{
            width: 12,
            height: 12,
            borderRadius: 999,
            backgroundColor: "#EF4444",
            opacity: 0.45 + 0.55 * pulse,
            boxShadow: "0 0 14px rgba(239, 68, 68, 0.9)",
          }}
        />
        <span
          style={{
            color: "#F1F5F9",
            fontSize: 19,
            fontWeight: 700,
            letterSpacing: "0.14em",
            fontFamily: FONT_STACK,
          }}
        >
          REC · PRUEBA REMOTION
        </span>
      </div>

      {/* Top Right Live Timecode */}
      <div
        style={{
          position: "absolute",
          top: 58,
          right: 68,
          padding: "10px 18px",
          borderRadius: 999,
          backgroundColor: "rgba(9, 11, 16, 0.72)",
          border: "1px solid rgba(34, 211, 238, 0.25)",
          color: "#22D3EE",
          fontSize: 19,
          fontWeight: 700,
          letterSpacing: "0.1em",
          fontFamily: "ui-monospace, SFMono-Regular, Menlo, monospace",
        }}
      >
        {timecode}
      </div>
    </AbsoluteFill>
  );
};

const PARTICLES = [
  { x: 180, y: 220, size: 16, speedX: 18, speedY: -12, kind: "ring", color: "#22D3EE" },
  { x: 1680, y: 260, size: 14, speedX: -22, speedY: 14, kind: "plus", color: "#A855F7" },
  { x: 340, y: 780, size: 12, speedX: 15, speedY: -20, kind: "diamond", color: "#34D399" },
  { x: 1540, y: 800, size: 18, speedX: -16, speedY: -16, kind: "ring", color: "#818CF8" },
  { x: 960, y: 170, size: 10, speedX: 12, speedY: 10, kind: "dot", color: "#22D3EE" },
  { x: 1320, y: 180, size: 14, speedX: -14, speedY: 18, kind: "diamond", color: "#F472B6" },
  { x: 520, y: 210, size: 12, speedX: 20, speedY: 12, kind: "plus", color: "#22D3EE" },
  { x: 1120, y: 860, size: 10, speedX: -18, speedY: -14, kind: "dot", color: "#C084FC" },
] as const;

const FloatingParticles: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const t = frame / fps;

  return (
    <AbsoluteFill style={{ pointerEvents: "none" }}>
      {PARTICLES.map((p, idx) => {
        const dx = p.speedX * t;
        const dy = p.speedY * t + Math.sin(t * 2 + idx) * 8;
        const rot = t * (idx % 2 === 0 ? 32 : -28);

        return (
          <div
            key={idx}
            style={{
              position: "absolute",
              left: p.x,
              top: p.y,
              width: p.size,
              height: p.size,
              opacity: 0.48,
              translate: `${dx}px ${dy}px`,
              rotate: `${rot}deg`,
            }}
          >
            {p.kind === "ring" && (
              <div
                style={{
                  width: "100%",
                  height: "100%",
                  borderRadius: 999,
                  border: `2px solid ${p.color}`,
                }}
              />
            )}
            {p.kind === "dot" && (
              <div
                style={{
                  width: "100%",
                  height: "100%",
                  borderRadius: 999,
                  backgroundColor: p.color,
                  boxShadow: `0 0 10px ${p.color}`,
                }}
              />
            )}
            {p.kind === "diamond" && (
              <div
                style={{
                  width: "100%",
                  height: "100%",
                  border: `2px solid ${p.color}`,
                  rotate: "45deg",
                }}
              />
            )}
            {p.kind === "plus" && (
              <svg viewBox="0 0 24 24" width="100%" height="100%">
                <path
                  d="M12 3v18M3 12h18"
                  stroke={p.color}
                  strokeWidth="3"
                  strokeLinecap="round"
                />
              </svg>
            )}
          </div>
        );
      })}
    </AbsoluteFill>
  );
};

const KenBurnsImage: React.FC<{
  src: string;
  scaleFrom: number;
  scaleTo: number;
  translateFrom: string;
  translateTo: string;
  rotateFrom: string;
  rotateTo: string;
}> = ({
  src,
  scaleFrom,
  scaleTo,
  translateFrom,
  translateTo,
  rotateFrom,
  rotateTo,
}) => {
  const frame = useCurrentFrame();
  const { durationInFrames } = useVideoConfig();

  return (
    <AbsoluteFill style={{ overflow: "hidden" }}>
      <Img
        src={src}
        style={{
          width: "100%",
          height: "100%",
          objectFit: "cover",
          scale: interpolate(frame, [0, durationInFrames], [scaleFrom, scaleTo], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
          }),
          translate: interpolate(
            frame,
            [0, durationInFrames],
            [translateFrom, translateTo],
            {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
            },
          ),
          rotate: interpolate(
            frame,
            [0, durationInFrames],
            [rotateFrom, rotateTo],
            {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
            },
          ),
        }}
      />
      {/* Dark readability vignette */}
      <AbsoluteFill
        style={{
          backgroundImage:
            "radial-gradient(circle at 50% 50%, rgba(9, 11, 16, 0.42) 0%, rgba(9, 11, 16, 0.82) 100%)",
        }}
      />
    </AbsoluteFill>
  );
};

const SoundwaveRings: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const rings = [0, 0.45, 0.9];

  return (
    <AbsoluteFill
      style={{
        justifyContent: "center",
        alignItems: "center",
        pointerEvents: "none",
      }}
    >
      {rings.map((offsetSec, i) => {
        const cycle = ((frame / fps + offsetSec) % 1.35) / 1.35;
        const scale = interpolate(cycle, [0, 1], [0.45, 1.45]);
        const opacity = interpolate(cycle, [0, 0.25, 1], [0, 0.42, 0]);

        return (
          <div
            key={i}
            style={{
              position: "absolute",
              width: 560,
              height: 560,
              borderRadius: 999,
              border: "2px solid rgba(34, 211, 238, 0.7)",
              boxShadow: "0 0 24px rgba(34, 211, 238, 0.25)",
              scale,
              opacity,
            }}
          />
        );
      })}
    </AbsoluteFill>
  );
};

const KineticLine: React.FC<{
  eyebrow: string;
  headline: string;
  gradient?: boolean;
}> = ({ eyebrow, headline, gradient = false }) => {
  const frame = useCurrentFrame();
  const { fps, durationInFrames } = useVideoConfig();

  const enterEnd = Math.round(0.28 * fps);
  const exitStart = Math.max(
    enterEnd + 1,
    durationInFrames - Math.round(0.22 * fps),
  );

  return (
    <AbsoluteFill
      style={{
        justifyContent: "center",
        alignItems: "center",
        padding: "0 120px",
      }}
    >
      <div
        style={{
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          textAlign: "center",
          gap: 16,
          padding: "36px 56px",
          borderRadius: 28,
          backgroundColor: "rgba(9, 11, 16, 0.52)",
          border: "1px solid rgba(255, 255, 255, 0.12)",
          boxShadow: "0 24px 80px rgba(0, 0, 0, 0.55)",
          opacity: interpolate(
            frame,
            [0, enterEnd, exitStart, durationInFrames],
            [0, 1, 1, 0],
            {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
            },
          ),
          scale: interpolate(frame, [0, enterEnd], [0.88, 1], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
            easing: Easing.bezier(0.16, 1, 0.3, 1),
          }),
          translate: interpolate(frame, [0, enterEnd], ["0px 36px", "0px 0px"], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
            easing: Easing.bezier(0.16, 1, 0.3, 1),
          }),
        }}
      >
        <span
          style={{
            fontSize: 32,
            fontWeight: 700,
            letterSpacing: "0.18em",
            textTransform: "uppercase",
            color: "#CBD5E1",
            fontFamily: FONT_STACK,
          }}
        >
          {eyebrow}
        </span>

        <h1
          style={{
            margin: 0,
            fontSize: 92,
            fontWeight: 900,
            lineHeight: 1.05,
            letterSpacing: "-0.02em",
            fontFamily: FONT_STACK,
            ...(gradient
              ? {
                  backgroundImage:
                    "linear-gradient(90deg, #22D3EE 0%, #818CF8 50%, #C084FC 100%)",
                  WebkitBackgroundClip: "text",
                  color: "transparent",
                  filter: "drop-shadow(0 0 28px rgba(56, 189, 248, 0.45))",
                }
              : {
                  color: "#F8FAFC",
                  textShadow: "0 8px 32px rgba(0, 0, 0, 0.65)",
                }),
          }}
        >
          {headline}
        </h1>
      </div>
    </AbsoluteFill>
  );
};

const SceneWipeTransition: React.FC = () => {
  const frame = useCurrentFrame();
  const { durationInFrames } = useVideoConfig();

  const x1 = interpolate(frame, [0, durationInFrames], ["-120% 0%", "140% 0%"], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.bezier(0.65, 0, 0.35, 1),
  });

  const x2 = interpolate(frame, [0, durationInFrames], ["-140% 0%", "120% 0%"], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.bezier(0.65, 0, 0.35, 1),
  });

  return (
    <AbsoluteFill style={{ pointerEvents: "none", overflow: "hidden" }}>
      <div
        style={{
          position: "absolute",
          top: -200,
          bottom: -200,
          left: 0,
          width: "55%",
          background:
            "linear-gradient(90deg, transparent 0%, rgba(34, 211, 238, 0.85) 50%, transparent 100%)",
          rotate: "14deg",
          translate: x1,
        }}
      />
      <div
        style={{
          position: "absolute",
          top: -200,
          bottom: -200,
          left: 0,
          width: "35%",
          background:
            "linear-gradient(90deg, transparent 0%, rgba(168, 85, 247, 0.9) 50%, transparent 100%)",
          rotate: "14deg",
          translate: x2,
        }}
      />
    </AbsoluteFill>
  );
};

const RemotionTimelineBackdrop: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, durationInFrames } = useVideoConfig();

  const playheadX = interpolate(frame, [0, durationInFrames], [120, 1280], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const gearRotate = `${(frame / fps) * 90}deg`;
  const gearRotateReverse = `${-(frame / fps) * 65}deg`;

  const cardScale = interpolate(frame, [0, durationInFrames], [0.98, 1.05], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const pillFloat1 = Math.sin((frame / fps) * 4) * 10;
  const pillFloat2 = Math.cos((frame / fps) * 3.5) * 12;

  return (
    <AbsoluteFill
      style={{
        justifyContent: "center",
        alignItems: "center",
        scale: cardScale,
      }}
    >
      {/* Ambient neon backdrop */}
      <AbsoluteFill
        style={{
          backgroundImage:
            "radial-gradient(circle at 50% 45%, rgba(56, 189, 248, 0.22) 0%, rgba(129, 140, 248, 0.14) 38%, rgba(9, 11, 16, 0.95) 78%)",
        }}
      />

      {/* Rotating Vector Gears */}
      <svg
        width="340"
        height="340"
        viewBox="0 0 100 100"
        style={{
          position: "absolute",
          top: 90,
          left: 130,
          opacity: 0.22,
          rotate: gearRotate,
        }}
      >
        <circle
          cx="50"
          cy="50"
          r="34"
          fill="none"
          stroke="#22D3EE"
          strokeWidth="6"
          strokeDasharray="10 8"
        />
        <circle cx="50" cy="50" r="16" fill="none" stroke="#22D3EE" strokeWidth="3" />
      </svg>

      <svg
        width="260"
        height="260"
        viewBox="0 0 100 100"
        style={{
          position: "absolute",
          bottom: 140,
          right: 160,
          opacity: 0.24,
          rotate: gearRotateReverse,
        }}
      >
        <circle
          cx="50"
          cy="50"
          r="34"
          fill="none"
          stroke="#A855F7"
          strokeWidth="6"
          strokeDasharray="12 6"
        />
        <circle cx="50" cy="50" r="14" fill="none" stroke="#A855F7" strokeWidth="3" />
      </svg>

      {/* Holographic Timeline Window */}
      <div
        style={{
          width: 1420,
          height: 540,
          borderRadius: 28,
          backgroundColor: "rgba(15, 23, 42, 0.62)",
          border: "1px solid rgba(56, 189, 248, 0.28)",
          boxShadow: "0 0 80px rgba(56, 189, 248, 0.15)",
          padding: 36,
          display: "flex",
          flexDirection: "column",
          justifyContent: "space-between",
          position: "relative",
          opacity: 0.65,
        }}
      >
        {/* Top bar dots */}
        <div style={{ display: "flex", gap: 10 }}>
          <div style={{ width: 14, height: 14, borderRadius: 999, backgroundColor: "#FB7185" }} />
          <div style={{ width: 14, height: 14, borderRadius: 999, backgroundColor: "#FBBF24" }} />
          <div style={{ width: 14, height: 14, borderRadius: 999, backgroundColor: "#34D399" }} />
        </div>

        {/* Tracks */}
        <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
          <div style={{ display: "flex", gap: 18 }}>
            <div
              style={{
                width: 360,
                height: 64,
                borderRadius: 14,
                background: "linear-gradient(90deg, rgba(34,211,238,0.45), rgba(56,189,248,0.2))",
                border: "1px solid rgba(34,211,238,0.6)",
              }}
            />
            <div
              style={{
                width: 520,
                height: 64,
                borderRadius: 14,
                background: "linear-gradient(90deg, rgba(129,140,248,0.45), rgba(168,85,247,0.25))",
                border: "1px solid rgba(168,85,247,0.6)",
              }}
            />
          </div>

          <div style={{ display: "flex", gap: 18, paddingLeft: 140 }}>
            <div
              style={{
                width: 440,
                height: 64,
                borderRadius: 14,
                background: "linear-gradient(90deg, rgba(52,211,153,0.4), rgba(16,185,129,0.2))",
                border: "1px solid rgba(52,211,153,0.6)",
              }}
            />
            <div
              style={{
                width: 320,
                height: 64,
                borderRadius: 14,
                background: "linear-gradient(90deg, rgba(244,114,182,0.4), rgba(251,113,133,0.2))",
                border: "1px solid rgba(251,113,133,0.6)",
              }}
            />
          </div>

          <div
            style={{
              width: "100%",
              height: 52,
              borderRadius: 14,
              background: "rgba(34, 211, 238, 0.14)",
              border: "1px solid rgba(34, 211, 238, 0.3)",
            }}
          />
        </div>

        {/* Moving Playhead Scrubber */}
        <div
          style={{
            position: "absolute",
            top: 24,
            bottom: 24,
            left: playheadX,
            width: 4,
            backgroundColor: "#22D3EE",
            boxShadow: "0 0 20px #22D3EE",
          }}
        >
          <div
            style={{
              width: 18,
              height: 18,
              borderRadius: 4,
              backgroundColor: "#22D3EE",
              translate: "-7px -6px",
              rotate: "45deg",
            }}
          />
        </div>
      </div>

      {/* Floating Motion Pills */}
      <div
        style={{
          position: "absolute",
          top: 190,
          right: 200,
          padding: "12px 24px",
          borderRadius: 14,
          backgroundColor: "rgba(34, 211, 238, 0.14)",
          border: "1px solid rgba(34, 211, 238, 0.45)",
          color: "#67E8F9",
          fontSize: 22,
          fontWeight: 700,
          fontFamily: "ui-monospace, SFMono-Regular, Menlo, monospace",
          translate: `0px ${pillFloat1}px`,
        }}
      >
        {"<Video /> · 30 FPS"}
      </div>

      <div
        style={{
          position: "absolute",
          bottom: 200,
          left: 190,
          padding: "12px 24px",
          borderRadius: 14,
          backgroundColor: "rgba(168, 85, 247, 0.16)",
          border: "1px solid rgba(168, 85, 247, 0.45)",
          color: "#E9D5FF",
          fontSize: 22,
          fontWeight: 700,
          fontFamily: "ui-monospace, SFMono-Regular, Menlo, monospace",
          translate: `0px ${pillFloat2}px`,
        }}
      >
        {"interpolate(frame)"}
      </div>
    </AbsoluteFill>
  );
};

const PunchlineCard: React.FC<{
  text: string;
  color: string;
  borderColor: string;
  glowColor: string;
  icon: "check" | "cross";
  align: "left" | "right";
}> = ({ text, color, borderColor, glowColor, icon, align }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const enterEnd = Math.round(0.3 * fps);
  const startX = align === "left" ? "-64px 0px" : "64px 0px";
  const shake =
    icon === "cross" && frame > enterEnd && frame < enterEnd + 10
      ? Math.sin((frame - enterEnd) * 1.8) * 3
      : 0;

  return (
    <div
      style={{
        display: "flex",
        alignItems: "center",
        gap: 20,
        padding: "26px 40px",
        borderRadius: 24,
        backgroundColor: "rgba(9, 11, 16, 0.72)",
        border: `2px solid ${borderColor}`,
        boxShadow: `0 0 42px ${glowColor}`,
        opacity: interpolate(frame, [0, enterEnd], [0, 1], {
          extrapolateLeft: "clamp",
          extrapolateRight: "clamp",
        }),
        translate: interpolate(frame, [0, enterEnd], [startX, "0px 0px"], {
          extrapolateLeft: "clamp",
          extrapolateRight: "clamp",
          easing: Easing.bezier(0.16, 1, 0.3, 1),
        }),
        scale: interpolate(frame, [0, enterEnd], [0.85, 1], {
          extrapolateLeft: "clamp",
          extrapolateRight: "clamp",
          easing: Easing.bezier(0.16, 1, 0.3, 1),
        }),
        rotate: `${shake}deg`,
      }}
    >
      {icon === "check" ? (
        <svg width="48" height="48" viewBox="0 0 24 24" fill="none">
          <circle cx="12" cy="12" r="10" stroke={color} strokeWidth="2.5" />
          <path
            d="M7.5 12.5l3 3 6-6"
            stroke={color}
            strokeWidth="2.5"
            strokeLinecap="round"
            strokeLinejoin="round"
          />
        </svg>
      ) : (
        <svg width="48" height="48" viewBox="0 0 24 24" fill="none">
          <circle cx="12" cy="12" r="10" stroke={color} strokeWidth="2.5" />
          <path
            d="M9 9l6 6M15 9l-6 6"
            stroke={color}
            strokeWidth="2.5"
            strokeLinecap="round"
          />
        </svg>
      )}
      <span
        style={{
          fontSize: 64,
          fontWeight: 900,
          color,
          fontFamily: FONT_STACK,
          letterSpacing: "-0.02em",
        }}
      >
        {text}
      </span>
    </div>
  );
};

const SpoilerClimax: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const enterEnd = Math.round(0.3 * fps);
  const burstProgress = interpolate(frame, [0, 0.7 * fps], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.bezier(0.16, 1, 0.3, 1),
  });

  const sparks = [0, 45, 90, 135, 180, 225, 270, 315];

  return (
    <div
      style={{
        position: "relative",
        marginTop: 28,
        display: "flex",
        justifyContent: "center",
        alignItems: "center",
      }}
    >
      {/* Burst rays */}
      {sparks.map((angle, idx) => {
        const rad = (angle * Math.PI) / 180;
        const dist = 60 + 130 * burstProgress;
        const x = Math.cos(rad) * dist;
        const y = Math.sin(rad) * dist * 0.45;
        const sparkOpacity = interpolate(burstProgress, [0, 0.2, 1], [0, 1, 0]);

        return (
          <div
            key={idx}
            style={{
              position: "absolute",
              width: 12,
              height: 12,
              borderRadius: 999,
              backgroundColor: idx % 2 === 0 ? "#34D399" : "#22D3EE",
              translate: `${x}px ${y}px`,
              opacity: sparkOpacity,
              boxShadow: "0 0 12px #34D399",
            }}
          />
        );
      })}

      <div
        style={{
          padding: "18px 40px",
          borderRadius: 999,
          backgroundColor: "rgba(16, 185, 129, 0.22)",
          border: "2px solid rgba(52, 211, 153, 0.65)",
          color: "#6EE7B7",
          fontSize: 36,
          fontWeight: 900,
          letterSpacing: "0.04em",
          fontFamily: FONT_STACK,
          boxShadow: "0 0 42px rgba(52, 211, 153, 0.38)",
          opacity: interpolate(frame, [0, enterEnd], [0, 1], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
          }),
          scale: interpolate(frame, [0, enterEnd], [0.8, 1], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
            easing: Easing.bezier(0.16, 1, 0.3, 1),
          }),
          translate: interpolate(frame, [0, enterEnd], ["0px 24px", "0px 0px"], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
            easing: Easing.bezier(0.16, 1, 0.3, 1),
          }),
        }}
      >
        ✓ Spoiler: sí funcionó
      </div>
    </div>
  );
};

const PunchlineScene: React.FC = () => {
  const { fps } = useVideoConfig();

  return (
    <AbsoluteFill>
      <KenBurnsImage
        src={staticFile("scene-yesno.jpg")}
        scaleFrom={1.03}
        scaleTo={1.15}
        translateFrom="0px 10px"
        translateTo="0px -14px"
        rotateFrom="-0.5deg"
        rotateTo="0.5deg"
      />

      <AbsoluteFill
        style={{
          justifyContent: "center",
          alignItems: "center",
          padding: "0 100px",
        }}
      >
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            gap: 20,
          }}
        >
          <div
            style={{
              display: "flex",
              flexDirection: "row",
              alignItems: "center",
              gap: 44,
            }}
          >
            <PunchlineCard
              text="Puede que sí..."
              color="#34D399"
              borderColor="rgba(52, 211, 153, 0.5)"
              glowColor="rgba(52, 211, 153, 0.25)"
              icon="check"
              align="left"
            />

            <Sequence from={Math.round(0.8 * fps)} layout="none">
              <PunchlineCard
                text="...puede que no."
                color="#FB7185"
                borderColor="rgba(251, 113, 133, 0.5)"
                glowColor="rgba(251, 113, 133, 0.25)"
                icon="cross"
                align="right"
              />
            </Sequence>
          </div>

          <Sequence from={Math.round(1.4 * fps)} layout="none">
            <SpoilerClimax />
          </Sequence>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

const AudioBars: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const barCount = 32;
  const activeEnvelope = interpolate(
    frame,
    [0, 0.4 * fps, 5.2 * fps, 5.8 * fps],
    [0.2, 1, 1, 0.15],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    },
  );

  return (
    <div
      style={{
        position: "absolute",
        bottom: 64,
        left: 0,
        right: 0,
        height: 72,
        display: "flex",
        justifyContent: "center",
        alignItems: "flex-end",
        gap: 10,
      }}
    >
      {Array.from({ length: barCount }).map((_, index) => {
        const wave =
          0.35 +
          0.35 * Math.sin((frame / fps) * 8.5 + index * 0.65) +
          0.3 * Math.cos((frame / fps) * 5.2 - index * 0.4);
        const height = Math.max(10, Math.round(14 + 54 * wave * activeEnvelope));

        return (
          <div
            key={index}
            style={{
              width: 10,
              height,
              borderRadius: 999,
              background:
                "linear-gradient(180deg, #22D3EE 0%, #818CF8 55%, #C084FC 100%)",
              opacity: 0.9,
            }}
          />
        );
      })}
    </div>
  );
};

const ProgressBar: React.FC = () => {
  const frame = useCurrentFrame();
  const { durationInFrames } = useVideoConfig();

  const progress = interpolate(frame, [0, durationInFrames], [0, 100], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  return (
    <div
      style={{
        position: "absolute",
        bottom: 0,
        left: 0,
        right: 0,
        height: 6,
        backgroundColor: "rgba(255, 255, 255, 0.1)",
      }}
    >
      <div
        style={{
          height: "100%",
          width: `${progress}%`,
          background: "linear-gradient(90deg, #22D3EE 0%, #A855F7 100%)",
        }}
      />
    </div>
  );
};

const OutroFade: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps, durationInFrames } = useVideoConfig();

  const fadeStart = durationInFrames - Math.round(0.4 * fps);

  return (
    <AbsoluteFill
      style={{
        backgroundColor: "#090B10",
        pointerEvents: "none",
        opacity: interpolate(frame, [fadeStart, durationInFrames], [0, 1], {
          extrapolateLeft: "clamp",
          extrapolateRight: "clamp",
        }),
      }}
    />
  );
};

export const IntroPrueba: React.FC = () => {
  const { fps } = useVideoConfig();

  return (
    <AbsoluteFill
      style={{
        backgroundColor: "#090B10",
        overflow: "hidden",
      }}
    >
      <Audio src={staticFile("intro-audio.m4a")} />

      {/* Scene 1: Mic & Recording Test (0s -> 2.1s) */}
      <Sequence from={0} durationInFrames={Math.round(2.1 * fps)}>
        <AbsoluteFill>
          <KenBurnsImage
            src={staticFile("scene-mic.jpg")}
            scaleFrom={1.04}
            scaleTo={1.16}
            translateFrom="-16px 8px"
            translateTo="16px -12px"
            rotateFrom="-0.6deg"
            rotateTo="0.4deg"
          />
          <SoundwaveRings />

          <Sequence from={0} durationInFrames={Math.round(0.75 * fps)}>
            <KineticLine
              eyebrow="PROYECTO LIMBO × REMOTION"
              headline="INICIANDO PRUEBA"
            />
          </Sequence>

          <Sequence
            from={Math.round(0.75 * fps)}
            durationInFrames={Math.round(1.35 * fps)}
          >
            <KineticLine eyebrow="Esta es una" headline="PRUEBA DE GRABACIÓN" />
          </Sequence>
        </AbsoluteFill>
      </Sequence>

      {/* Scene 2: Remotion Holographic Timeline (2.1s -> 3.5s) */}
      <Sequence
        from={Math.round(2.1 * fps)}
        durationInFrames={Math.round(1.4 * fps)}
      >
        <AbsoluteFill>
          <RemotionTimelineBackdrop />
          <KineticLine
            eyebrow="para ver si"
            headline="REMOTION FUNCIONA"
            gradient
          />
        </AbsoluteFill>
      </Sequence>

      {/* Scene 3: Puede que sí / Puede que no (3.5s -> 6.0s) */}
      <Sequence
        from={Math.round(3.5 * fps)}
        durationInFrames={Math.round(2.5 * fps)}
      >
        <PunchlineScene />
      </Sequence>

      {/* Motion Graphic Wipes between scenes */}
      <Sequence
        from={Math.round(2.0 * fps)}
        durationInFrames={Math.round(0.28 * fps)}
      >
        <SceneWipeTransition />
      </Sequence>

      <Sequence
        from={Math.round(3.4 * fps)}
        durationInFrames={Math.round(0.28 * fps)}
      >
        <SceneWipeTransition />
      </Sequence>

      {/* Global Overlays */}
      <FloatingParticles />
      <CameraViewfinderHUD />
      <AudioBars />
      <ProgressBar />
      <OutroFade />
    </AbsoluteFill>
  );
};
