import { execFile } from "child_process";
import { promisify } from "util";

const execFileAsync = promisify(execFile);

function escape(s: string): string {
  return s.replace(/\\/g, "\\\\").replace(/"/g, '\\"');
}

export interface NotifyInput {
  title: string;
  body: string;
  sound?: string;
}

export async function fireNotification({ title, body, sound }: NotifyInput): Promise<void> {
  const parts = [`display notification "${escape(body)}" with title "${escape(title)}"`];
  if (sound) parts.push(`sound name "${escape(sound)}"`);
  const script = parts.join(" ");
  try {
    await execFileAsync("osascript", ["-e", script]);
  } catch (err) {
    console.error("Notification failed:", err);
  }
}
