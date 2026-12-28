import { StyleSheet, View } from 'react-native';
import Svg, { Circle, G, Line, Path, Rect } from 'react-native-svg';

const snowDots = [
  { cx: 18, cy: 62, opacity: 0.36, r: 1.5 },
  { cx: 47, cy: 176, opacity: 0.52, r: 2.1 },
  { cx: 74, cy: 279, opacity: 0.28, r: 1.2 },
  { cx: 103, cy: 91, opacity: 0.42, r: 1.4 },
  { cx: 131, cy: 208, opacity: 0.4, r: 2.3 },
  { cx: 163, cy: 34, opacity: 0.34, r: 1.2 },
  { cx: 185, cy: 338, opacity: 0.4, r: 1.5 },
  { cx: 214, cy: 144, opacity: 0.3, r: 1.1 },
  { cx: 241, cy: 250, opacity: 0.55, r: 2.2 },
  { cx: 268, cy: 82, opacity: 0.44, r: 1.6 },
  { cx: 294, cy: 383, opacity: 0.32, r: 1.3 },
  { cx: 319, cy: 192, opacity: 0.42, r: 2 },
  { cx: 344, cy: 48, opacity: 0.25, r: 1.1 },
  { cx: 342, cy: 308, opacity: 0.44, r: 1.7 },
  { cx: 22, cy: 460, opacity: 0.36, r: 1.4 },
  { cx: 78, cy: 532, opacity: 0.5, r: 2 },
  { cx: 116, cy: 410, opacity: 0.28, r: 1.2 },
  { cx: 156, cy: 618, opacity: 0.36, r: 1.4 },
  { cx: 213, cy: 482, opacity: 0.42, r: 1.8 },
  { cx: 254, cy: 704, opacity: 0.3, r: 1.2 },
  { cx: 298, cy: 570, opacity: 0.4, r: 1.6 },
  { cx: 334, cy: 660, opacity: 0.5, r: 2.1 },
] as const;

const pineSprigs = [
  { rotate: -38, scale: 0.68, x: 48, y: 76 },
  { rotate: 7, scale: 0.76, x: 80, y: 86 },
  { rotate: 10, scale: 0.84, x: 116, y: 99 },
  { rotate: -8, scale: 0.9, x: 154, y: 108 },
  { rotate: -30, scale: 0.94, x: 196, y: 98 },
  { rotate: -25, scale: 0.96, x: 235, y: 79 },
  { rotate: -17, scale: 0.82, x: 275, y: 56 },
] as const;

const miniPineNeedles = [
  [9, 54, 26, 29], [16, 59, 39, 37], [25, 64, 48, 50], [37, 68, 59, 61],
  [25, 63, 12, 37], [39, 68, 24, 48], [51, 71, 34, 58], [60, 73, 44, 70],
] as const;

function PineSprig({ x, y, rotate, scale }: { x: number; y: number; rotate: number; scale: number }) {
  const needles = [
    [5, -16, 10], [10, -22, 16], [16, -24, 22], [23, -25, 30], [30, -24, 38], [37, -22, 46], [44, -19, 54], [51, -16, 62],
    [5, 17, 11], [11, 23, 17], [17, 26, 24], [24, 27, 31], [31, 25, 39], [38, 23, 47], [45, 20, 55], [52, 16, 63],
  ] as const;

  return (
    <G transform={`translate(${x} ${y}) rotate(${rotate}) scale(${scale})`}>
      <Line stroke="#173C2B" strokeLinecap="round" strokeWidth="4" x1="0" x2="68" y1="0" y2="0" />
      <G stroke="#2F7150" strokeLinecap="round" strokeWidth="2.5">
        {needles.map(([from, toY, toX], index) => (
          <Line key={`${from}-${toY}-${index}`} x1={from} x2={toX} y1="0" y2={toY} />
        ))}
      </G>
      <G opacity="0.78" stroke="#4C936C" strokeLinecap="round" strokeWidth="1.05">
        <Line x1="9" x2="22" y1="-4" y2="-17" />
        <Line x1="20" x2="34" y1="4" y2="18" />
        <Line x1="32" x2="46" y1="-3" y2="-16" />
        <Line x1="44" x2="58" y1="3" y2="15" />
      </G>
    </G>
  );
}

/** A quiet seasonal texture behind content. It is mounted only for the New Year palette. */
export function NewYearBackground() {
  return (
    <View accessibilityElementsHidden pointerEvents="none" style={styles.background}>
      <Svg height="100%" preserveAspectRatio="none" viewBox="0 0 360 760" width="100%">
        <Rect fill="rgba(204, 226, 229, 0.018)" height="760" width="360" x="0" y="0" />
        <G fill="#E8F3EE">
          {snowDots.map(dot => (
            <Circle key={`${dot.cx}-${dot.cy}`} cx={dot.cx} cy={dot.cy} fillOpacity={dot.opacity} r={dot.r} />
          ))}
        </G>
        <G opacity={0.14} stroke="#5F8175" strokeLinecap="round" strokeWidth="2">
          <Path d="M0 0C20 11 45 14 74 10M0 9C18 24 42 28 69 23" />
          <Line x1="14" x2="42" y1="4" y2="39" />
          <Line x1="30" x2="58" y1="3" y2="34" />
          <Line x1="0" x2="31" y1="33" y2="58" />
        </G>
        <G opacity={0.38} stroke="#D8E3E0" strokeLinecap="round" strokeWidth="1.2">
          <Path d="M94 120v14m-7-7h14M91 123l6 6m0-6-6 6" />
          <Path d="M291 236v16m-8-8h16m-13-5 10 10m0-10-10 10" />
          <Path d="M47 511v12m-6-6h12m-10-4 8 8m0-8-8 8" />
          <Path d="M238 586v14m-7-7h14m-11-5 9 9m0-9-9 9" />
        </G>
      </Svg>
    </View>
  );
}

/** The spruce, warm lights and bow from the seasonal chat-list header. */
export function NewYearHeaderDecoration() {
  return (
    <View accessibilityElementsHidden pointerEvents="none" style={styles.headerDecoration}>
      <Svg height="100%" viewBox="0 0 340 142" width="100%">
        <Path d="M40 73C112 109 178 120 250 76c30-18 52-36 84-49" fill="none" stroke="#173929" strokeLinecap="round" strokeWidth="12" />
        <Path d="M40 73C112 109 178 120 250 76c30-18 52-36 84-49" fill="none" opacity={0.9} stroke="#2C6247" strokeLinecap="round" strokeWidth="4" />
        {pineSprigs.map(sprig => <PineSprig key={`${sprig.x}-${sprig.y}`} {...sprig} />)}
        <G fill="#FFD778">
          <Circle cx="81" cy="74" fillOpacity={0.22} r="13" />
          <Circle cx="81" cy="74" r="4.2" />
          <Circle cx="118" cy="88" fillOpacity={0.22} r="13" />
          <Circle cx="118" cy="88" r="4.2" />
          <Circle cx="157" cy="101" fillOpacity={0.22} r="13" />
          <Circle cx="157" cy="101" r="4.2" />
          <Circle cx="207" cy="94" fillOpacity={0.22} r="13" />
          <Circle cx="207" cy="94" r="4.2" />
          <Circle cx="260" cy="67" fillOpacity={0.22} r="13" />
          <Circle cx="260" cy="67" r="4.2" />
          <Circle cx="307" cy="48" fillOpacity={0.22} r="13" />
          <Circle cx="307" cy="48" r="4.2" />
        </G>
        <G>
          <Path d="M231 50c-18-13-31-8-32 4-1 12 16 19 32 8-7 11-3 23 7 28 10-8 12-18 7-29 17 6 31-3 30-15-2-12-16-14-30 2-2-11-11-17-21-14-8 3-8 11 7 16Z" fill="#C93D42" />
          <Path d="M235 52c-10-7-19-6-23 0m32 4c9-8 18-9 24-4M238 61c-3 10-2 19 4 26" fill="none" stroke="#F2766C" strokeLinecap="round" strokeWidth="2.4" />
          <Circle cx="239" cy="55" fill="#E55A53" r="8" />
          <Path d="m237 64-4 26 10-16 5 14 2-24" fill="#A92C37" />
        </G>
      </Svg>
    </View>
  );
}

/** Small spruce hints inside the green floating action button. */
export function NewYearFabFoliage() {
  return (
    <View accessibilityElementsHidden pointerEvents="none" style={styles.fabFoliage}>
      <Svg height="100%" viewBox="0 0 72 58" width="100%">
        <Path d="M1 57C23 48 45 33 70 4" fill="none" opacity="0.72" stroke="#D5F2D9" strokeLinecap="round" strokeWidth="2.6" />
        <G opacity="0.72" stroke="#E3F7E4" strokeLinecap="round" strokeWidth="1.6">
          {miniPineNeedles.map(([x1, y1, x2, y2], index) => (
            <Line key={`${x1}-${y1}-${index}`} x1={x1} x2={x2} y1={y1} y2={y2} />
          ))}
        </G>
        <Circle cx="62" cy="11" fill="#FFE7A6" fillOpacity="0.8" r="2" />
      </Svg>
    </View>
  );
}

/** A small non-interactive Santa hat layered over existing chat avatars. */
export function NewYearAvatarHat() {
  return (
    <View accessibilityElementsHidden pointerEvents="none" style={styles.avatarHat}>
      <Svg height="100%" viewBox="0 0 38 30" width="100%">
        <Path d="M6 18C7 8 15 2 25 4c5 1 8 5 8 10-4-2-8-1-12 2-5 4-10 5-15 2Z" fill="#C83A3F" />
        <Path d="M10 17c5-3 13-4 19-1-1 4-5 6-10 6-5 0-9-2-9-5Z" fill="#F4F2E8" />
        <Circle cx="31" cy="10" fill="#FAF8EF" r="4.5" />
        <Path d="M8 18c7-4 14-3 21-1" fill="none" stroke="#F9F6EB" strokeLinecap="round" strokeWidth="2" />
      </Svg>
    </View>
  );
}

const styles = StyleSheet.create({
  background: {
    ...StyleSheet.absoluteFill,
  },
  headerDecoration: {
    height: 122,
    position: 'absolute',
    right: -22,
    top: 34,
    width: 230,
  },
  fabFoliage: {
    bottom: -4,
    height: 56,
    position: 'absolute',
    right: -4,
    width: 70,
  },
  avatarHat: {
    height: 25,
    left: 15,
    position: 'absolute',
    top: 4,
    width: 32,
    zIndex: 2,
  },
});
