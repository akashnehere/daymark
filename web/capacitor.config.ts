import type { CapacitorConfig } from "@capacitor/cli";

const config: CapacitorConfig = {
  appId: "com.akashnehere.daymark",
  appName: "DayMark",
  webDir: "dist",
  backgroundColor: "#08090B",
  android: {
    allowMixedContent: false
  },
  plugins: {
    LocalNotifications: {
      iconColor: "#C4F36B"
    }
  }
};

export default config;
