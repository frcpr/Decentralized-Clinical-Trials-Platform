import { describe, it, expect, beforeEach } from "vitest";

interface OracleIntegrationState {
  admin: string;
  paused: boolean;
  oracleCount: bigint;
  oracles: Map<string, { registeredAt: bigint; isActive: boolean; updateCount: bigint }>;
  dataFeeds: Map<string, { oracle: string; trialId: string; dataType: bigint; value: string; timestamp: bigint }>;
}

const mockContract: OracleIntegrationState = {
  admin: "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM",
  paused: false,
  oracleCount: 0n,
  oracles: new Map(),
  dataFeeds: new Map(),
};

const isAdmin = (caller: string) => caller === mockContract.admin;

const mockOracleIntegration = {
  registerOracle(caller: string, oracle: string) {
    if (mockContract.paused) return { error: 504 };
    if (!isAdmin(caller)) return { error: 500 };
    if (oracle === "SP000000000000000000002Q6VF78") return { error: 501 };
    if (mockContract.oracles.has(oracle)) return { error: 506 };
    mockContract.oracles.set(oracle, { registeredAt: 100n, isActive: true, updateCount: 0n });
    mockContract.oracleCount += 1n;
    return { value: true };
  },

  deactivateOracle(caller: string, oracle: string) {
    if (mockContract.paused) return { error: 504 };
    if (!isAdmin(caller)) return { error: 500 };
    if (!mockContract.oracles.has(oracle)) return { error: 506 };
    mockContract.oracles.set(oracle, { ...mockContract.oracles.get(oracle)!, isActive: false });
    return { value: true };
  },

  submitData(caller: string, dataId: string, trialId: string, dataType: bigint, value: string) {
    if (mockContract.paused) return { error: 504 };
    if (dataId === "0x0000000000000000000000000000000000000000000000000000000000000000") return { error: 502 };
    if (!mockContract.oracles.has(caller)) return { error: 506 };
    if (!mockContract.oracles.get(caller)!.isActive) return { error: 500 };
    if (dataType > 2n) return { error: 505 };
    mockContract.dataFeeds.set(dataId, { oracle: caller, trialId, dataType, value, timestamp: 100n });
    const oracle = mockContract.oracles.get(caller)!;
    mockContract.oracles.set(caller, { ...oracle, updateCount: oracle.updateCount + 1n });
    return { value: true };
  },

  updateData(caller: string, dataId: string, value: string) {
    if (mockContract.paused) return { error: 504 };
    if (dataId === "0x0000000000000000000000000000000000000000000000000000000000000000") return { error: 502 };
    const data = mockContract.dataFeeds.get(dataId);
    if (!data) return { error: 503 };
    if (caller !== data.oracle) return { error: 500 };
    mockContract.dataFeeds.set(dataId, { ...data, value, timestamp: 100n });
    const oracle = mockContract.oracles.get(caller)!;
    mockContract.oracles.set(caller, { ...oracle, updateCount: oracle.updateCount + 1n });
    return { value: true };
  },

  getDataFeed(dataId: string) {
    const data = mockContract.dataFeeds.get(dataId);
    return data ? { value: data } : { error: 503 };
  },
};

describe("OracleIntegration Contract", () => {
  beforeEach(() => {
    mockContract.admin = "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM";
    mockContract.paused = false;
    mockContract.oracleCount = 0n;
    mockContract.oracles = new Map();
    mockContract.dataFeeds = new Map();
  });

  it("should register an oracle", () => {
    const result = mockOracleIntegration.registerOracle(mockContract.admin, "ST2CY5...");
    expect(result).toEqual({ value: true });
    expect(mockContract.oracles.get("ST2CY5...")).toEqual({
      registeredAt: 100n,
      isActive: true,
      updateCount: 0n,
    });
    expect(mockContract.oracleCount).toBe(1n);
  });

  it("should deactivate an oracle", () => {
    mockOracleIntegration.registerOracle(mockContract.admin, "ST2CY5...");
    const result = mockOracleIntegration.deactivateOracle(mockContract.admin, "ST2CY5...");
    expect(result).toEqual({ value: true });
    expect(mockContract.oracles.get("ST2CY5...")!.isActive).toBe(false);
  });

  it("should submit data feed", () => {
    mockOracleIntegration.registerOracle(mockContract.admin, "ST2CY5...");
    const dataId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    const trialId = "0xabcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890";
    const result = mockOracleIntegration.submitData("ST2CY5...", dataId, trialId, 1n, "data");
    expect(result).toEqual({ value: true });
    expect(mockContract.dataFeeds.get(dataId)).toEqual({
      oracle: "ST2CY5...",
      trialId,
      dataType: 1n,
      value: "data",
      timestamp: 100n,
    });
  });

  it("should update data feed", () => {
    mockOracleIntegration.registerOracle(mockContract.admin, "ST2CY5...");
    const dataId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    const trialId = "0xabcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890";
    mockOracleIntegration.submitData("ST2CY5...", dataId, trialId, 1n, "data");
    const result = mockOracleIntegration.updateData("ST2CY5...", dataId, "updated-data");
    expect(result).toEqual({ value: true });
    expect(mockContract.dataFeeds.get(dataId)!.value).toBe("updated-data");
  });

  it("should prevent data submission when paused", () => {
    mockContract.paused = true;
    const dataId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    const trialId = "0xabcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890";
    const result = mockOracleIntegration.submitData("ST2CY5...", dataId, trialId, 1n, "data");
    expect(result).toEqual({ error: 504 });
  });
});