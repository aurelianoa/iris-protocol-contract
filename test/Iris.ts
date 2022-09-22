import { expect } from "chai";
import { ethers } from "hardhat";
import { Signer } from "ethers";
import {Iris, EmitterTest, ListenerTets} from "../typechain";

describe("Iris protocol", function () {
    let owner: Signer;
    let iris: Iris;
    let emitter: EmitterTest;
    let listener: ListenerTets;
    let listener2: ListenerTets;
    
    beforeEach(async function () {
        [owner] = await ethers.getSigners();

        const irisFactory = await ethers.getContractFactory("Iris");
        iris = await irisFactory.connect(owner).deploy();
        await iris.deployed();

        const emitterTestFactory = await ethers.getContractFactory("EmitterTest");
        emitter = await emitterTestFactory.connect(owner).deploy();
        await emitter.deployed();

        const listenerTestFactory = await ethers.getContractFactory("ListenerTest");
        listener = await listenerTestFactory.connect(owner).deploy();
        await listener.deployed();

        listener2 = await listenerTestFactory.connect(owner).deploy();
        await listener2.deployed();

        await iris.setChannel(emitter.address, [listener.address, listener2.address]);
    });

    it("Listeners receives the desired message using the Iris Protocol Channel", async function () {
        await emitter.testBroadcast(iris.address, "testIrisEvent", "This is a test message");

        expect(await listener.getReceivedMessage()).to.equal("This is a test message");
        expect(await listener2.getReceivedMessage()).to.equal("This is a test message");
    });

    it("Listeners should receive the desired data", async function () {
        await emitter.testBroadcastWithData(iris.address, "testIrisEvent");

        expect(await listener.getLastMessageWithData(emitter.address)).to.equal(true);
        expect(await listener2.getLastMessageWithData(emitter.address)).to.equal(true);
    });

    describe("Restrictions", function () {
        beforeEach(async function () {
            await iris.setChannel(emitter.address, [listener.address, listener2.address]);
        });
        it("Can't register same listener twice", async function () {
            await iris.setListener(emitter.address, listener2.address);

            const listeners = await iris.getListeners(emitter.address);
            expect(listeners.length).to.equal(2);
        });
        it("Can't send message if channel is closed", async function () {
            await iris.setChannelStatus(emitter.address, false);

            await expect(emitter.testBroadcast(iris.address, "testIrisEvent", "This is a test message"))
            .to.be
            .revertedWith("Channel no active");
        })
    });
    
    
});
