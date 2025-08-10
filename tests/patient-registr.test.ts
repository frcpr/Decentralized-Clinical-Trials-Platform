import { describe, it, expect, beforeEach } from "vitest";

interface PatientRegistryState {
  admin: string;
  paused: boolean;
  patientCount: bigint;
  patients: Map<string, { isRegistered: boolean; registrationTimestamp: bigint; lastUpdated: bigint }>;
  consents: Map<string, { consented: boolean; timestamp: bigint; dataAccessLevel: bigint }>;
}

const mockContract: PatientRegistryState = {
  admin: "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM",
  paused: false,
  patientCount: 0n,
  patients: new Map(),
  consents: new Map(),
};

const isAdmin = (caller: string) => caller === mockContract.admin;

const mockPatientRegistry = {
  setPaused(caller: string, pause: boolean) {
    if (!isAdmin(caller)) return { error: 100 };
    mockContract.paused = pause;
    return { value: pause };
  },

  registerPatient(caller: string) {
    if (mockContract.paused) return { error: 105 };
    if (caller === "SP000000000000000000002Q6VF78") return { error: 104 };
    if (mockContract.patients.has(caller)) return { error: 101 };
    mockContract.patients.set(caller, {
      isRegistered: true,
      registrationTimestamp: 100n,
      lastUpdated: 100n,
    });
    mockContract.patientCount += 1n;
    return { value: true };
  },

  giveConsent(caller: string, trialId: string, accessLevel: bigint) {
    if (mockContract.paused) return { error: 105 };
    if (trialId === "0x0000000000000000000000000000000000000000000000000000000000000000") return { error: 103 };
    if (!mockContract.patients.has(caller)) return { error: 102 };
    if (accessLevel > 2n) return { error: 108 };
    const key = `${caller}-${trialId}`;
    if (mockContract.consents.has(key)) return { error: 106 };
    mockContract.consents.set(key, { consented: true, timestamp: 100n, dataAccessLevel: accessLevel });
    return { value: true };
  },

  revokeConsent(caller: string, trialId: string) {
    if (mockContract.paused) return { error: 105 };
    if (trialId === "0x0000000000000000000000000000000000000000000000000000000000000000") return { error: 103 };
    if (!mockContract.patients.has(caller)) return { error: 102 };
    const key = `${caller}-${trialId}`;
    if (!mockContract.consents.has(key)) return { error: 107 };
    mockContract.consents.delete(key);
    return { value: true };
  },

  isRegistered(patient: string) {
    return { value: mockContract.patients.has(patient) };
  },

  getPatientProfile(patient: string) {
    const profile = mockContract.patients.get(patient);
    return profile ? { value: profile } : { error: 102 };
  },

  getConsentStatus(patient: string, trialId: string) {
    const key = `${patient}-${trialId}`;
    const consent = mockContract.consents.get(key);
    return consent ? { value: consent } : { error: 107 };
  },
};

describe("PatientRegistry Contract", () => {
  beforeEach(() => {
    mockContract.admin = "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM";
    mockContract.paused = false;
    mockContract.patientCount = 0n;
    mockContract.patients = new Map();
    mockContract.consents = new Map();
  });

  it("should register a new patient", () => {
    const result = mockPatientRegistry.registerPatient("ST2CY5...");
    expect(result).toEqual({ value: true });
    expect(mockContract.patients.get("ST2CY5...")).toEqual({
      isRegistered: true,
      registrationTimestamp: 100n,
      lastUpdated: 100n,
    });
    expect(mockContract.patientCount).toBe(1n);
  });

  it("should prevent duplicate registration", () => {
    mockPatientRegistry.registerPatient("ST2CY5...");
    const result = mockPatientRegistry.registerPatient("ST2CY5...");
    expect(result).toEqual({ error: 101 });
  });

  it("should allow giving consent", () => {
    mockPatientRegistry.registerPatient("ST2CY5...");
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    const result = mockPatientRegistry.giveConsent("ST2CY5...", trialId, 1n);
    expect(result).toEqual({ value: true });
    expect(mockContract.consents.get(`ST2CY5...-${trialId}`)).toEqual({
      consented: true,
      timestamp: 100n,
      dataAccessLevel: 1n,
    });
  });

  it("should prevent consent for unregistered patient", () => {
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    const result = mockPatientRegistry.giveConsent("ST2CY5...", trialId, 1n);
    expect(result).toEqual({ error: 102 });
  });

  it("should allow revoking consent", () => {
    mockPatientRegistry.registerPatient("ST2CY5...");
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    mockPatientRegistry.giveConsent("ST2CY5...", trialId, 1n);
    const result = mockPatientRegistry.revokeConsent("ST2CY5...", trialId);
    expect(result).toEqual({ value: true });
    expect(mockContract.consents.has(`ST2CY5...-${trialId}`)).toBe(false);
  });

  it("should prevent revoking non-existent consent", () => {
    mockPatientRegistry.registerPatient("ST2CY5...");
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    const result = mockPatientRegistry.revokeConsent("ST2CY5...", trialId);
    expect(result).toEqual({ error: 107 });
  });

  it("should not allow actions when paused", () => {
    mockPatientRegistry.setPaused(mockContract.admin, true);
    const result = mockPatientRegistry.registerPatient("ST2CY5...");
    expect(result).toEqual({ error: 105 });
  });
});