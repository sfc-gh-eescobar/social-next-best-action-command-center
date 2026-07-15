/** @type {import('tailwindcss').Config} */
export default {
  content: ['./index.html', './src/**/*.{js,ts,jsx,tsx}'],
  theme: {
    extend: {
      colors: {
        // light / corporate-white base
        paper: '#FBFAF7',     // page background (warm white)
        ink: '#1A1410',       // primary text (warm near-black)
        panel: '#FFFFFF',     // card surface
        panel2: '#F2EEE7',    // subtle fills, table headers, pills
        edge: '#E7E0D5',      // warm borders
        muted: '#7A7264',     // secondary text (warm gray)
        // brand accents (swap these hexes to match your brand)
        gold: '#A37C06',      // primary accent / CTA
        goldDark: '#8A6905',
        mocha: '#75291A',     // secondary / deep
        // primary/secondary brand tokens used across the app
        brand: '#A37C06',
        brand2: '#75291A',
        // functional/semantic
        flame: '#C2410C',
        lime: '#15803D',
        amber: '#B45309',
        danger: '#C0392B',
      },
      fontFamily: {
        sans: ['Inter', 'system-ui', 'sans-serif'],
      },
      boxShadow: {
        card: '0 1px 2px rgba(26,20,16,0.04), 0 8px 24px rgba(26,20,16,0.06)',
      },
    },
  },
  plugins: [],
};
