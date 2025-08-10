import { describe, it, expect, beforeEach } from "vitest";

interface TrialManagementState {
  admin: string;
  paused: boolean;
  trialCount: bigint;
  trials: Map<string, { creator: string; createdAt: bigint; status: bigint; milestoneCount: bigint; participantCount: bigint }>;
  enrollments: Map<string, { enrolledAt: bigint }>;
  milestones: Map<string, { description: string; dueBlock: bigint; completed: boolean; completedAt?: bigint }>;
}

const mockContract: TrialManagementState = {
  admin: "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM",
  paused: false,
  trialCount: 0n,
  trials: new Map(),
  enrollments: new Map(),
  milestones: new Map(),
};

const isAdmin = (caller: string) => caller === mockContract.admin;

const mockTrialManagement = {
  createTrial(caller: string, trialId: string, milestoneCount: bigint) {
    if (mockContract.paused) return { error: 206 };
    if (trialId === "0x0000000000000000000000000000000000000000000000000000000000000000") return { error: 201 };
    if (mockContract.trials.has(trialId)) return { error: 202 };
    if (milestoneCount <= 0n) return { error: 207 };
    mockContract.trials.set(trialId, {
      creator: caller,
      createdAt: 100n,
      status: 0n,
      milestoneCount,
      participantCount: 0n,
    });
    mockContract.trialCount += 1n;
    return { value: true };
  },

  addMilestone(caller: string, trialId: string, milestoneId: bigint, description: string, dueBlock: bigint) {
    if (mockContract.paused) return { error: 206 };
    if (trialId === "0x0000000000000000000000000000000000000000000000000000000000000000") return { error: 201 };
    const trial = mockContract.trials.get(trialId);
    if (!trial) return { error: 203 };
    if (caller !== trial.creator) return { error: 200 };
    if (milestoneId > trial.milestoneCount) return { error: 207 };
    mockContract.milestones.set(`${trialId}-${milestoneId}`, { description, dueBlock, completed: false });
    return { value: true };
  },

  enroll(caller: string, trialId: string) {
    if (mockContract.paused) return { error: 206 };
    if (trialId === "0x0000000000000000000000000000000000000000000000000000000000000000") return { error: 201 };
    const trial = mockContract.trials.get(trialId);
    if (!trial) return { error: 203 };
    if (trial.status !== 1n) return { error: 208 };
    const key = `${trialId}-${caller}`;
    if (mockContract.enrollments.has(key)) return { error: 205 };
    mockContract.enrollments.set(key, { enrolledAt: 100n });
    trial.participantCount += 1n;
    return { value: true };
  },

  completeMilestone(caller: string, trialId: string, milestoneId: bigint) {
    if (mockContract.paused) return { error: 206 };
    if (trialId === "0x0000000000000000000000000000000000000000000000000000000000000000") return { error: 201 };
    const trial = mockContract.trials.get(trialId);
    if (!trial) return { error: 203 };
    if (caller !== trial.creator) return { error: 200 };
    const key = `${trialId}-${milestoneId}`;
    const milestone = mockContract.milestones.get(key);
    if (!milestone) return { error: 207 };
    if (100n < milestone.dueBlock) return { error: 208 };
    mockContract.milestones.set(key, { ...milestone, completed: true, completedAt: 100n });
    return { value: true };
  },

  getTrial(trialId: string) {
    const trial = mockContract.trials.get(trialId);
    return trial ? { value: trial } : { error: 203 };
  },
};

describe("TrialManagement Contract", () => {
  beforeEach(() => {
    mockContract.admin = "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM";
    mockContract.paused = false;
    mockContract.trialCount = 0n;
    mockContract.trials = new Map();
    mockContract.enrollments = new Map();
    mockContract.milestones = new Map();
  });

  it("should create a new trial", () => {
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    const result = mockTrialManagement.createTrial("ST2CY5...", trialId, 3n);
    expect(result).toEqual({ value: true });
    expect(mockContract.trials.get(trialId)).toEqual({
      creator: "ST2CY5...",
      createdAt: 100n,
      status: 0n,
      milestoneCount: 3n,
      participantCount: 0n,
    });
    expect(mockContract.trialCount).toBe(1n);
  });

  it("should prevent duplicate trial creation", () => {
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    mockTrialManagement.createTrial("ST2CY5...", trialId, 3n);
    const result = mockTrialManagement.createTrial("ST2CY5...", trialId, 3n);
    expect(result).toEqual({ error: 202 });
  });

  it("should add a milestone", () => {
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    mockTrialManagement.createTrial("ST2CY5...", trialId, 3n);
    const result = mockTrialManagement.addMilestone("ST2CY5...", trialId, 1n, "Submit initial data", 200n);
    expect(result).toEqual({ value: true });
    expect(mockContract.milestones.get(`${trialId}-1`)).toEqual({
      description: "Submit initial data",
      dueBlock: 200n,
      completed: false,
    });
  });

  it("should allow enrollment", () => {
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    mockTrialManagement.createTrial("ST2CY5...", trialId, 3n);
    mockContract.trials.set(trialId, { ...mockContract.trials.get(trialId)!, status: 1n });
    const result = mockTrialManagement.enroll("ST3NB...", trialId);
    expect(result).toEqual({ value: true });
    expect(mockContract.enrollments.get(`${trialId}-ST3NB...`)).toEqual({ enrolledAt: 100n });
    expect(mockContract.trials.get(trialId)!.participantCount).toBe(1n);
  });

  it("should complete a milestone", () => {
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    mockTrialManagement.createTrial("ST2CY5...", trialId, 3n);
    mockTrialManagement.addMilestone("ST2CY5...", trialId, 1n, "Submit initial data", 50n);
    const result = mockTrialManagement.completeMilestone("ST2CY5...", trialId, 1n);
    expect(result).toEqual({ value: true });
    expect(mockContract.milestones.get(`${trialId}-1`)!.completed).toBe(true);
  });
});