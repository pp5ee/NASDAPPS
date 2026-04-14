const { ethers } = require("hardhat");
const { expect } = require("chai");

describe("NasChat", function () {
  let nasChat;
  let owner;
  let user1;
  let user2;

  beforeEach(async function () {
    [owner, user1, user2] = await ethers.getSigners();

    const NasChat = await ethers.getContractFactory("NasChat");
    nasChat = await NasChat.deploy();
    await nasChat.waitForDeployment();
  });

  describe("Deployment", function () {
    it("should set creator as owner", async function () {
      expect(await nasChat.creator()).to.equal(owner.address);
    });
  });

  describe("Login", function () {
    it("should allow user to login", async function () {
      const tx = await nasChat.connect(user1).login("encrypted_password");
      await tx.wait();

      const pass = await nasChat.getPass(user1.address);
      expect(pass).to.equal("encrypted_password");
    });

    it("should not allow blacklisted user to login", async function () {
      // 将用户加入黑名单
      await nasChat.connect(owner).addBlackList(user1.address, "Spam");

      await expect(
        nasChat.connect(user1).login("password")
      ).to.be.revertedWith("Blacklist user, contact administrator please");
    });
  });

  describe("Nickname", function () {
    it("should allow setting nickname", async function () {
      await nasChat.connect(user1).modifyNick("Alice");

      const nick = await nasChat.getNickname(user1.address);
      expect(nick).to.equal("Alice");
    });

    it("should allow changing nickname", async function () {
      await nasChat.connect(user1).modifyNick("Alice");
      await nasChat.connect(user1).modifyNick("Bob");

      const nick = await nasChat.getNickname(user1.address);
      expect(nick).to.equal("Bob");
    });

    it("should not allow same nickname", async function () {
      await nasChat.connect(user1).modifyNick("Alice");

      await expect(
        nasChat.connect(user1).modifyNick("Alice")
      ).to.be.revertedWith("Commit a different nick name please");
    });

    it("should reject invalid nickname", async function () {
      await expect(
        nasChat.connect(user1).modifyNick("A@#$")
      ).to.be.revertedWith("Illegal nick name");
    });
  });

  describe("Transfer", function () {
    it("should allow user to transfer", async function () {
      // 先给 user1 一些 ETH
      await owner.sendTransaction({
        to: user1.address,
        value: ethers.parseEther("10")
      });

      const balanceBefore = await ethers.provider.getBalance(user2.address);

      const tx = await nasChat.connect(user1).userTrans(user2.address, ethers.parseEther("1"));
      await tx.wait();

      const balanceAfter = await ethers.provider.getBalance(user2.address);
      expect(balanceAfter).to.equal(balanceBefore + ethers.parseEther("1"));
    });

    it("should record transfer", async function () {
      await owner.sendTransaction({
        to: user1.address,
        value: ethers.parseEther("10")
      });

      await nasChat.connect(user1).userTrans(user2.address, ethers.parseEther("1"));

      const [recipients, amounts, blockHeights] = await nasChat.connect(user1).queryTrans();

      expect(recipients[0]).to.equal(user2.address);
      expect(amounts[0]).to.equal(ethers.parseEther("1"));
    });

    it("should not allow transfer to zero address", async function () {
      await owner.sendTransaction({
        to: user1.address,
        value: ethers.parseEther("10")
      });

      await expect(
        nasChat.connect(user1).userTrans(ethers.ZeroAddress, ethers.parseEther("1"))
      ).to.be.revertedWith("Invalid address");
    });

    it("should not allow transfer to self", async function () {
      await owner.sendTransaction({
        to: user1.address,
        value: ethers.parseEther("10")
      });

      await expect(
        nasChat.connect(user1).userTrans(user1.address, ethers.parseEther("1"))
      ).to.be.revertedWith("Cannot transfer to yourself");
    });
  });

  describe("Blacklist", function () {
    it("should allow admin to add to blacklist", async function () {
      const tx = await nasChat.connect(owner).addBlackList(user1.address, "Spam behavior");
      await tx.wait();

      const isBlacklisted = await nasChat.isBlacklisted(user1.address);
      expect(isBlacklisted).to.be.true;
    });

    it("should allow admin to remove from blacklist", async function () {
      await nasChat.connect(owner).addBlackList(user1.address, "Spam");
      await nasChat.connect(owner).removeFromBlack(user1.address);

      const isBlacklisted = await nasChat.isBlacklisted(user1.address);
      expect(isBlacklisted).to.be.false;
    });

    it("should not allow non-admin to add blacklist", async function () {
      await expect(
        nasChat.connect(user1).addBlackList(user2.address, "Spam")
      ).to.be.revertedWith("Permission denied");
    });

    it("should not allow non-admin to remove blacklist", async function () {
      await expect(
        nasChat.connect(user1).removeFromBlack(user2.address)
      ).to.be.revertedWith("Permission denied");
    });
  });
});