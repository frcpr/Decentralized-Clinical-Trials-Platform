import { describe, it, expect, beforeEach } from "vitest";

interface DataAccessState {
  admin: string;
  paused: boolean;
  requestCount: bigint;
  accessRequests: Map<bigint, { trialId: string; patient: string; requester: string; accessLevel: bigint; status: bigint; requestedAt: bigint; respondedAt?: bigint }>;
}

const mockContract: DataAccessState = {
  admin: "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM",
  paused: false,
  requestCount: 0n,
  accessRequests: new Map(),
};

const isAdmin = (caller: string) => caller === mockContract.admin;

const mockDataAccess = {
  requestAccess(caller: string, trialId: string, patient: string, accessLevel: bigint) {
    if (mockContract.paused) return { error: 306 };
    if (trialId === "0x0000000000000000000000000000000000000000000000000000000000000000") return { error: 301 };
    if (accessLevel > 2n) return { error: 303 };
    if (patient === "SP000000000000000000002Q6VF78") return { error: 300 };
    const requestId = mockContract.requestCount + 1n;
    mockContract.accessRequests.set(requestId, {
      trialId,
      patient,
      requester: caller,
      accessLevel,
      status: 0n,
      requestedAt: 100n,
    });
    mockContract.requestCount = requestId;
    return { value: requestId };
  },

  approveAccess(caller: string, requestId: bigint) {
    if (mockContract.paused) return { error: 306 };
    const request = mockContract.accessRequests.get(requestId);
    if (!request) return { error: 305 };
    if (caller !== request.patient) return { error: 300 };
    if (request.status !== 0n) return { error: 304 };
    mockContract.accessRequests.set(requestId, { ...request, status: 1n, respondedAt: 100n });
    return { value: true };
  },

  rejectAccess(caller: string, requestId: bigint) {
    if (mockContract.paused) return { error: 306 };
    const request = mockContract.accessRequests.get(requestId);
    if (!request) return { error: 305 };
    if (caller !== request.patient) return { error: 300 };
    if (request.status !== 0n) return { error: 304 };
    mockContract.accessRequests.set(requestId, { ...request, status: 2n, respondedAt: 100n });
    return { value: true };
  },

  revokeAccess(caller: string, requestId: bigint) {
    if (mockContract.paused) return { error: 306 };
    const request = mockContract.accessRequests.get(requestId);
    if (!request) return { error: 305 };
    if (caller !== request.patient) return { error: 300 };
    if (request.status !== 1n) return { error: 305 };
    mockContract.accessRequests.set(requestId, { ...request, status: 2n, respondedAt: 100n });
    return { value: true };
  },

  getAccessRequest(requestId: bigint) {
    const request = mockContract.accessRequests.get(requestId);
    return request ? { value: request } : { error: 305 };
  },
};

describe("DataAccess Contract", () => {
  beforeEach(() => {
    mockContract.admin = "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM";
    mockContract.paused = false;
    mockContract.requestCount = 0n;
    mockContract.accessRequests = new Map();
  });

  it("should request data access", () => {
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    const result = mockDataAccess.requestAccess("ST2CY5...", trialId, "ST3NB...", 1n);
    expect(result.value).toBe(1n);
    expect(mockContract.accessRequests.get(1n)).toEqual({
      trialId,
      patient: "ST3NB...",
      requester: "ST2CY5...",
      accessLevel: 1n,
      status: 0n,
      requestedAt: 100n,
    });
  });

  it("should approve access request", () => {
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    mockDataAccess.requestAccess("ST2CY5...", trialId, "ST3NB...", 1n);
    const result = mockDataAccess.approveAccess("ST3NB...", 1n);
    expect(result).toEqual({ value: true });
    expect(mockContract.accessRequests.get(1n)!.status).toBe(1n);
  });

  it("should reject access request", () => {
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    mockDataAccess.requestAccess("ST2CY5...", trialId, "ST3NB...", 1n);
    const result = mockDataAccess.rejectAccess("ST3NB...", 1n);
    expect(result).toEqual({ value: true });
    expect(mockContract.accessRequests.get(1n)!.status).toBe(2n);
  });

  it("should revoke access", () => {
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    mockDataAccess.requestAccess("ST2CY5...", trialId, "ST3NB...", 1n);
    mockDataAccess.approveAccess("ST3NB...", 1n);
    const result = mockDataAccess.revokeAccess("ST3NB...", 1n);
    expect(result).toEqual({ value: true });
    expect(mockContract.accessRequests.get(1n)!.status).toBe(2n);
  });

  it("should prevent actions when paused", () => {
    mockContract.paused = true;
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    const result = mockDataAccess.requestAccess("ST2CY5...", trialId, "ST3NB...", 1n);
    expect(result).toEqual({ error: 306 });
  });
});