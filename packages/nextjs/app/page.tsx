"use client";

import { useState, useEffect } from "react";
import { Address } from "@scaffold-ui/components";
import type { NextPage } from "next";
import { formatUnits, parseUnits } from "viem";
import { useAccount } from "wagmi";
import { useScaffoldReadContract, useScaffoldWriteContract, useScaffoldEventHistory } from "~~/hooks/scaffold-eth";

const CLAWD_TOKEN = "0x9f86dB9fc6f7c9408e8Fda3Ff8ce4e78ac7a6b07";
const CF_ADDRESS = "0x75d19359207De12d27B01eE429743d4145D2cdC6";

const formatClawd = (v: bigint | undefined): string => {
  if (!v) return "0";
  const n = parseFloat(formatUnits(v, 18));
  if (n >= 1_000_000) return `${(n / 1_000_000).toFixed(2)}M`;
  if (n >= 1_000) return `${(n / 1_000).toFixed(1)}K`;
  return n.toFixed(0);
};

const Home: NextPage = () => {
  const { address } = useAccount();
  const [showCreate, setShowCreate] = useState(false);
  const [title, setTitle] = useState("");
  const [goal, setGoal] = useState("");
  const [durDays, setDurDays] = useState("30");
  const [fundAmt, setFundAmt] = useState("");
  const [isCreating, setIsCreating] = useState(false);
  const [isApproving, setIsApproving] = useState(false);
  const [fundingId, setFundingId] = useState<number | null>(null);

  const { data: totalBurned } = useScaffoldReadContract({ contractName: "CLAWDCrowdfund", functionName: "totalBurned" });
  const { data: totalRaised } = useScaffoldReadContract({ contractName: "CLAWDCrowdfund", functionName: "totalRaised" });
  const { data: allowance } = useScaffoldReadContract({ contractName: "CLAWD", functionName: "allowance", args: [address, CF_ADDRESS] });

  const { writeContractAsync: writeCF } = useScaffoldWriteContract("CLAWDCrowdfund");
  const { writeContractAsync: writeClawd } = useScaffoldWriteContract("CLAWD");

  const { data: createEvents } = useScaffoldEventHistory({
    contractName: "CLAWDCrowdfund", eventName: "CampaignCreated", fromBlock: 0n, watch: true,
  });

  const needsApproval = !allowance || allowance < parseUnits("1000000", 18);

  const handleApprove = async () => {
    setIsApproving(true);
    try { await writeClawd({ functionName: "approve", args: [CF_ADDRESS, parseUnits("999999999", 18)] }); }
    catch (e) { console.error(e); } finally { setIsApproving(false); }
  };

  const handleCreate = async () => {
    if (!title || !goal) return;
    setIsCreating(true);
    try {
      await writeCF({ functionName: "create", args: [title, parseUnits(goal, 18), BigInt(Number(durDays) * 86400)] });
      setTitle(""); setGoal(""); setShowCreate(false);
    } catch (e) { console.error(e); } finally { setIsCreating(false); }
  };

  const handleFund = async (id: number) => {
    if (!fundAmt) return;
    setFundingId(id);
    try { await writeCF({ functionName: "fund", args: [BigInt(id), parseUnits(fundAmt, 18)] }); }
    catch (e) { console.error(e); } finally { setFundingId(null); }
  };

  const list = (createEvents || []).map(e => ({
    id: Number((e.args as any).id || 0),
    creator: (e.args as any).creator,
    title: (e.args as any).title || "",
    goal: (e.args as any).goal || 0n,
    deadline: Number((e.args as any).deadline || 0),
  })).reverse();

  return (
    <div className="flex flex-col items-center grow pt-6 px-4 pb-12">
      <div className="w-full max-w-xl">
        <div className="text-center mb-8">
          <h1 className="text-5xl mb-4">💰</h1>
          <h2 className="text-3xl font-bold mb-2">CLAWD Crowdfund</h2>
          <p className="opacity-60">Fund projects. 3% burned on success. Refund on miss.</p>
        </div>

        <div className="grid grid-cols-2 gap-3 mb-6">
          <div className="bg-base-200 rounded-xl p-3 text-center">
            <p className="text-xl font-bold text-success">{formatClawd(totalRaised)}</p>
            <p className="text-xs opacity-60">Total Raised</p>
          </div>
          <div className="bg-base-200 rounded-xl p-3 text-center">
            <p className="text-xl font-bold text-error">{formatClawd(totalBurned)}</p>
            <p className="text-xs opacity-60">Burned 🔥</p>
          </div>
        </div>

        {address && !showCreate && (
          <button className="btn btn-primary w-full mb-6" onClick={() => setShowCreate(true)}>+ Create Campaign</button>
        )}

        {showCreate && (
          <div className="bg-base-200 rounded-2xl p-6 mb-6">
            <input className="input input-bordered w-full mb-3" placeholder="Campaign title" value={title} onChange={e => setTitle(e.target.value)} maxLength={100} />
            <input className="input input-bordered w-full mb-3" type="number" placeholder="Goal (CLAWD)" value={goal} onChange={e => setGoal(e.target.value)} />
            <input className="input input-bordered w-full mb-3" type="number" placeholder="Duration (days)" value={durDays} onChange={e => setDurDays(e.target.value)} />
            <div className="flex gap-2">
              <button className="btn btn-primary flex-1" disabled={isCreating} onClick={handleCreate}>{isCreating ? "..." : "Create"}</button>
              <button className="btn btn-ghost" onClick={() => setShowCreate(false)}>Cancel</button>
            </div>
          </div>
        )}

        {list.length === 0 ? (
          <div className="bg-base-200 rounded-2xl p-12 text-center opacity-40"><p className="text-4xl mb-2">💰</p><p>No campaigns yet.</p></div>
        ) : (
          <div className="space-y-4">
            {list.map(c => (
              <div key={c.id} className="bg-base-200 rounded-2xl p-5">
                <h3 className="font-bold text-lg mb-1">{c.title}</h3>
                <div className="text-sm opacity-60 mb-2 flex items-center gap-1">by <Address address={c.creator} /></div>
                <p className="text-primary font-bold mb-2">Goal: {formatClawd(c.goal)} CLAWD</p>
                {address && !needsApproval && (
                  <div className="flex gap-2">
                    <input className="input input-bordered input-sm flex-1" type="number" placeholder="Amount" value={fundAmt} onChange={e => setFundAmt(e.target.value)} />
                    <button className="btn btn-primary btn-sm" disabled={fundingId === c.id} onClick={() => handleFund(c.id)}>
                      {fundingId === c.id ? "..." : "Fund"}
                    </button>
                  </div>
                )}
                {needsApproval && address && (
                  <button className="btn btn-warning btn-sm" disabled={isApproving} onClick={handleApprove}>{isApproving ? "..." : "Approve"}</button>
                )}
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
};

export default Home;
