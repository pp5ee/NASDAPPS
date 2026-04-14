const { ethers } = require("hardhat");
const { expect } = require("chai");

describe("LuckyBag", function () {
  let luckyBag;
  let owner;
  let user;
  let user2;

  // 奖励: 1,0.5,0.2,0.1,0 (NAS)
  // 概率: 5,10,15,20,50 (%)
  const AWARDS = "1,0.5,0.2,0.1,0";
  const POSSIBILITIES = "5,10,15,20,50";
  const FEE = 0.1; // NAS
  const ONE_NAS_WEI = ethers.parseEther("1");

  beforeEach(async function () {
    [owner, user, user2] = await ethers.getSigners();

    const LuckyBag = await ethers.getContractFactory("LuckyBag");

    // 结束高度为当前高度 + 10000
    const endHeight = (await ethers.provider.getBlockNumber()) + 10000;

    luckyBag = await LuckyBag.deploy(FEE, AWARDS, POSSIBILITIES, endHeight);
    await luckyBag.waitForDeployment();
  });

  describe("Deployment", function () {
    it("should set correct fee", async function () {
      expect(await luckyBag.fee()).to.equal(ethers.parseEther(String(FEE)));
    });

    it("should set creator as owner", async function () {
      expect(await luckyBag.creator()).to.equal(owner.address);
    });

    it("should set correct end height", async function () {
      const endHeight = await luckyBag.endHeight();
      expect(endHeight).to.be.gt(await ethers.provider.getBlockNumber());
    });
  });

  describe("Charge", function () {
    it("should allow charging the contract", async function () {
      const tx = await owner.sendTransaction({
        to: luckyBag.getAddress(),
        value: ethers.parseEther("10")
      });
      await tx.wait();

      expect(await ethers.provider.getBalance(luckyBag.getAddress())).to.equal(ethers.parseEther("10"));
    });
  });

  describe("Open Lucky Bag", function () {
    beforeEach(async function () {
      // 先充值到奖池
      await owner.sendTransaction({
        to: luckyBag.getAddress(),
        value: ethers.parseEther("100")
      });
    });

    it("should allow opening a lucky bag with sufficient fee", async function () {
      const fee = await luckyBag.fee();

      const tx = await luckyBag.connect(user).open({
        value: fee
      });
      const receipt = await tx.wait();

      // 检查事件
      const event = receipt.logs.find(log => log.fragment && log.fragment.name === "Awarded");
      expect(event).to.not.be.undefined;
    });

    it("should fail with insufficient fee", async function () {
      const fee = await luckyBag.fee();

      await expect(
        luckyBag.connect(user).open({
          value: fee / 2n
        })
      ).to.be.revertedWith("Fee not enough");
    });

    it("should fail when balance is not enough", async function () {
      // 部署一个奖池余额不足的合约
      const LuckyBag = await ethers.getContractFactory("LuckyBag");
      const endHeight = (await ethers.provider.getBlockNumber()) + 10000;

      const smallBag = await LuckyBag.deploy(0.001, "10,0", "50,50", endHeight);
      await smallBag.waitForDeployment();

      // 只充值一点点
      await owner.sendTransaction({
        to: smallBag.getAddress(),
        value: ethers.parseEther("0.001")
      });

      await expect(
        smallBag.connect(user).open({
          value: ethers.parseEther("0.001")
        })
      ).to.be.revertedWith("Balance not enough");
    });
  });

  describe("Admin Functions", function () {
    it("should allow owner to withdraw", async function () {
      // 充值
      await owner.sendTransaction({
        to: luckyBag.getAddress(),
        value: ethers.parseEther("10")
      });

      const balanceBefore = await ethers.provider.getBalance(owner.address);

      // 提现
      const tx = await luckyBag.takeout(5);
      const receipt = await tx.wait();

      // 检查余额变化（扣除 gas）
      const balanceAfter = await ethers.provider.getBalance(owner.address);
      expect(balanceAfter).to.be.gt(balanceBefore - ethers.parseEther("5"));
    });

    it("should not allow non-owner to withdraw", async function () {
      await expect(
        luckyBag.connect(user).takeout(1)
      ).to.be.revertedWith("Permission denied");
    });
  });

  describe("Query Functions", function () {
    it("should return awards", async function () {
      const awards = await luckyBag.getAwards();
      expect(awards.length).to.equal(5);
    });

    it("should return possibilities", async function () {
      const possibilities = await luckyBag.getPossibilities();
      expect(possibilities.length).to.equal(5);
    });
  });
});