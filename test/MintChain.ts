import { expect } from "chai";
import { ethers } from "hardhat";
import { Signer } from "ethers";
import { Iris, MintContract, AirdropContract } from "../typechain-types";

describe.only("Mint and Airdrop Test", function () {
    let owner: Signer;
    let addr: Signer;
    let iris: Iris;
    let minter: MintContract;
    let airdrop: AirdropContract;

    beforeEach(async function () {
        [owner, addr] = await ethers.getSigners();

        const irisFactory = await ethers.getContractFactory("Iris");
        iris = await irisFactory.connect(owner).deploy();
        await iris.deployed();

        const minterFactory = await ethers.getContractFactory("MintContract");
        minter = await minterFactory.connect(owner).deploy();
        await minter.deployed();

        const airdropFactory = await ethers.getContractFactory("AirdropContract");
        airdrop = await airdropFactory.connect(owner).deploy();
        await airdrop.deployed();
        
        await iris.setChannel(minter.address, [airdrop.address]);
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

});