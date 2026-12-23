// This should stay synchronized with server/src/constants.ts

// e.g., sendNotification(For.commencedCompilation);
export enum For {
  commencedCompilation = 'comp_commenced',
  completedCompilation = 'comp_completed',
  errorDuringCompilation = 'error_during_compilation',
  compilationCouldntCommence = 'comp_couldnt_commence',
};

// This fork's `reach` script. The one at docs.reach.sh is upstream's,
// which sends telemetry.
export const REACH_SCRIPT_URL =
  'https://raw.githubusercontent.com/KBryan/verified-solidity/main/reach';
