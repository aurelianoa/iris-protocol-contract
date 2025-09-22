import { expect } from "chai";
import { ethers } from "hardhat";
import { Signer } from "ethers";
import { Iris, MintContract, AirdropContract, ListenerTest } from "../typechain-types";

describe("Mint and Airdrop Test", function () {
    let owner: Signer;
    let operator: Signer;
    let addr: Signer;
    let iris: Iris;
    let minter: MintContract;
    let airdrop: AirdropContract;
    let listener: ListenerTest;

    beforeEach(async function () {
        [owner, operator, addr] = await ethers.getSigners();

        const irisFactory = await ethers.getContractFactory("Iris");
        iris = await irisFactory.connect(owner).deploy();
        await iris.deployed();

        const minterFactory = await ethers.getContractFactory("MintContract");
        minter = await minterFactory.connect(owner).deploy();
        await minter.deployed();

        const airdropFactory = await ethers.getContractFactory("AirdropContract");
        airdrop = await airdropFactory.connect(owner).deploy();
        await airdrop.deployed();

        const listenerTestFactory = await ethers.getContractFactory("ListenerTest");
        listener = await listenerTestFactory.connect(owner).deploy();
        await listener.deployed();

        const ownerAddress = await owner.getAddress();
        const operatorAddress = await operator.getAddress();
        await iris.connect(owner).setAuthorizedAdmin(ownerAddress, true);
        await iris.connect(owner).setAuthorizedOperator(operatorAddress, true);

        await iris.connect(operator).setChannel(minter.address, [airdrop.address]);
        await iris.connect(operator).setChannelStatus(minter.address, true);
        //await airdrop.connect(owner).setChannel(minter.address, true);
    });

    it("Should receive the airdrop when mint", async function () {

        const holderAddress = await addr.getAddress();
        await minter.setChannel(iris.address);
        await minter.connect(addr).mint(4);

        expect(await minter.ownerOf(0)).to.equal(holderAddress);
        expect(await minter.ownerOf(1)).to.equal(holderAddress);
        expect(await minter.ownerOf(2)).to.equal(holderAddress);
        expect(await minter.ownerOf(3)).to.equal(holderAddress);

        /// received the airdrop

       expect(await airdrop.ownerOf(0)).to.equal(holderAddress);
    });

    it("Should Not receive the airdrop when mint", async function () {

        await minter.setChannel(iris.address);
        await minter.connect(addr).mint(1);

        await expect(airdrop.ownerOf(0)).to.be.revertedWithCustomError(airdrop, "OwnerQueryForNonexistentToken");
    });

    it("Should recieve and airdrop and some eth", async function () {
        await iris.connect(operator).addChannelListener(minter.address, listener.address);
        await minter.setChannel(iris.address);
        const holderAddress = await addr.getAddress();

        //fund contract
        await listener.connect(owner).fund({ value: ethers.utils.parseEther("2.0") });
        expect(await ethers.provider.getBalance(listener.address)).to.equal(ethers.utils.parseEther("2.0"));

        const listeners = await iris.getListeners(minter.address);
        expect(listeners.length).to.equal(2);

        // MINT
        await minter.connect(addr).mint(4);

        /// received the airdrop

        expect(await airdrop.ownerOf(0)).to.equal(holderAddress);

        /// received the ETH
        expect(await ethers.provider.getBalance(holderAddress)).to.greaterThanOrEqual(ethers.utils.parseEther("1000.9"));

    });

});