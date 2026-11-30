

export const loanActions = [
  'received',
  'request_return',
  'confirm_return',
  'request_cancellation',
  'confirm_cancellation',
] as const;

export const rewardIds = ['bronze_paw','blue_scarf','golden_crown'] as const;

export type RewardId = typeof rewardIds[number];
