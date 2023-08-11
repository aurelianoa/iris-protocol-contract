import { expect } from "chai";
import { ethers } from "hardhat";
import { Signer } from "ethers";
import {Iris, EmitterTest, ListenerTest, ListenerFailTest} from "../typechain-types";

describe("Iris protocol", function () {
    let owner: Signer;
    let receiver: Signer;
    let iris: Iris;
    let emitter: EmitterTest;
    let listener: ListenerTest;
    let listener2: ListenerTest;
    let listener3: ListenerTest;
    let listener4: ListenerFailTest;

    
    beforeEach(async function () {
        [owner, receiver] = await ethers.getSigners();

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

        listener3 = await listenerTestFactory.connect(owner).deploy();
        await listener3.deployed();
        
        const ownerAddress = await owner.getAddress();

        await iris.connect(owner).setChannel(emitter.address, [listener.address, listener2.address]);
        await listener.connect(owner).setChannel(emitter.address, true);
        await listener2.connect(owner).setChannel(emitter.address, true);
    });

    it("Listeners should receive the desired data", async function () {
        await iris.connect(owner).setChannelStatus(emitter.address, true);
        await emitter.testBroadcastWithData(iris.address, "testIrisEvent");

        expect(await listener.getLastMessageWithData(emitter.address)).to.equal(true);
        expect(await listener2.getLastMessageWithData(emitter.address)).to.equal(true);
    });
    
    it("Listeners triggers action when receive a message", async function () {
        //fund contracts
        await listener.connect(owner).fund({ value: ethers.utils.parseEther("2.0") });
        expect(await ethers.provider.getBalance(listener.address)).to.equal(ethers.utils.parseEther("2.0"));
        await listener2.connect(owner).fund({ value: ethers.utils.parseEther("2.0") });
        expect(await ethers.provider.getBalance(listener2.address)).to.equal(ethers.utils.parseEther("2.0"));

        
        const receiverAddress = await receiver.getAddress();
        await iris.connect(owner).setChannelStatus(emitter.address, true);

        await emitter.testBroadcastPayable(iris.address, "purchaseMade", receiverAddress, ethers.utils.parseEther("1.0"));
        expect(await ethers.provider.getBalance(receiverAddress)).to.equal(ethers.utils.parseEther("10002.0"));
    });
    
    
    describe("Restrictions", function () {
        beforeEach(async function () {
            await iris.connect(owner).setChannel(emitter.address, [listener.address, listener2.address]);
            await iris.connect(owner).setChannelStatus(emitter.address, true);
        });
        it("Can't register same listener twice", async function () {
            const tx = iris.connect(owner).addChannelListener(emitter.address, listener2.address);
            await expect(tx).to.be.revertedWithCustomError(iris, "ListenerAlreadyAdded");
            const listeners = await iris.getListeners(emitter.address);
            expect(listeners.length).to.equal(2);
        });
        it("Can't send message if channel is closed", async function () {
            await iris.connect(owner).setChannelStatus(emitter.address, false);

            await expect(emitter.testBroadcast(iris.address, "testIrisEvent"))
            .to.emit(iris, "ChannelNotActiveLog").withArgs(emitter.address);
        });
    });

    describe("Removing a listener", function () {
        beforeEach(async function () {
            await iris.connect(owner).setChannel(emitter.address, [listener.address, listener2.address]);
            await iris.connect(owner).setChannelStatus(emitter.address, true);
            await listener.connect(owner).setChannel(emitter.address, true);
            await listener2.connect(owner).setChannel(emitter.address, true);
        });
        it("Remove a listener", async function () {
            let listeners = await iris.getListeners(emitter.address);
            expect(listeners.length).to.equal(2);
            
            await iris.connect(owner).removeChannelListener(emitter.address, listener.address);

            
            listeners = await iris.getListeners(emitter.address);
            
            expect(listeners.length).to.equal(1);
        });

        it("Calls after listeners added and removed", async function () {
            await iris.connect(owner).setChannel(emitter.address, [listener.address, listener2.address]);
            await iris.connect(owner).setChannelStatus(emitter.address, true);
            await listener.connect(owner).setChannel(emitter.address, true);
            await listener2.connect(owner).setChannel(emitter.address, true);

            let listeners = await iris.getListeners(emitter.address);
            expect(listeners.length).to.equal(2);

            //fund contracts
            await listener.connect(owner).fund({ value: ethers.utils.parseEther("6.0") });
            expect(await ethers.provider.getBalance(listener.address)).to.equal(ethers.utils.parseEther("6.0"));
            await listener2.connect(owner).fund({ value: ethers.utils.parseEther("6.0") });
            expect(await ethers.provider.getBalance(listener2.address)).to.equal(ethers.utils.parseEther("6.0"));
            
            const receiverAddress = await receiver.getAddress();
            await emitter.testBroadcastPayable(iris.address, "purchaseMade", receiverAddress, ethers.utils.parseEther("1.0"));
            // will receive 2 eth more in a total of 4.
            expect(await ethers.provider.getBalance(receiverAddress)).to.equal(ethers.utils.parseEther("10004.0"));

            // adding one more listener

            // fund contract
            await listener3.connect(owner).fund({ value: ethers.utils.parseEther("2.0") });
            expect(await ethers.provider.getBalance(listener3.address)).to.equal(ethers.utils.parseEther("2.0"));

            await iris.connect(owner).addChannelListener(emitter.address, listener3.address);
            await listener3.connect(owner).setChannel(emitter.address, true);

            listeners = await iris.getListeners(emitter.address);
            
            expect(listeners.length).to.equal(3);

            await emitter.testBroadcastPayable(iris.address, "purchaseMade", receiverAddress, ethers.utils.parseEther("1.0"));
            // will receive 3 eth more in a total of 7.
            expect(await ethers.provider.getBalance(receiverAddress)).to.equal(ethers.utils.parseEther("10007.0"));

            // REMOVING 1 LISTENER

            await iris.connect(owner).removeChannelListener(emitter.address, listener2.address);
            
            listeners = await iris.getListeners(emitter.address);
            
            expect(listeners.length).to.equal(2);

            await emitter.testBroadcastPayable(iris.address, "purchaseMade", receiverAddress, ethers.utils.parseEther("1.0"));
            // will receive 2 eth more in a total of 9.
            expect(await ethers.provider.getBalance(receiverAddress)).to.equal(ethers.utils.parseEther("10009.0"));
        })

        it("Emitter must run with 0 listeners", async function () {
            await iris.connect(owner).setChannel(emitter.address, [listener.address, listener2.address]);
            await iris.connect(owner).setChannelStatus(emitter.address, true);
            const receiverAddress = await receiver.getAddress();

            expect(await ethers.provider.getBalance(receiverAddress)).to.equal(ethers.utils.parseEther("10009.0"));

            let listeners = await iris.getListeners(emitter.address);
            expect(listeners.length).to.equal(2);

            //fund contracts
            await listener.connect(owner).fund({ value: ethers.utils.parseEther("6.0") });
            expect(await ethers.provider.getBalance(listener.address)).to.equal(ethers.utils.parseEther("6.0"));
            await listener2.connect(owner).fund({ value: ethers.utils.parseEther("6.0") });
            expect(await ethers.provider.getBalance(listener2.address)).to.equal(ethers.utils.parseEther("6.0"));

            await iris.connect(owner).removeChannelListener(emitter.address, listener2.address);

            listeners = await iris.getListeners(emitter.address);
            expect(listeners.length).to.equal(1);

            await iris.connect(owner).removeChannelListener(emitter.address, listener.address);

            listeners = await iris.getListeners(emitter.address);
            expect(listeners.length).to.equal(0);

            const tx = await emitter.testBroadcastPayable(iris.address, "purchaseMade", receiverAddress, ethers.utils.parseEther("1.0"));
            
            expect(await ethers.provider.getBalance(receiverAddress)).to.equal(ethers.utils.parseEther("10009.0"));

        });
    });

    describe("Lazy calls", async function () {
        beforeEach(async function () {
            const listenerFailTestFactory = await ethers.getContractFactory("ListenerFailTest");
            listener4 = await listenerFailTestFactory.connect(owner).deploy();
            await listener4.deployed();

            await iris.connect(owner).setChannel(emitter.address, [listener.address, listener2.address, listener3.address, listener4.address]);
            await iris.connect(owner).setChannelStatus(emitter.address, true);
            await listener.connect(owner).setChannel(emitter.address, true);
            await listener2.connect(owner).setChannel(emitter.address, true);
            await listener3.connect(owner).setChannel(emitter.address, true);
            await listener4.connect(owner).setChannel(emitter.address, true);

            //fund contracts
            await listener.connect(owner).fund({ value: ethers.utils.parseEther("2.0") });
            await listener2.connect(owner).fund({ value: ethers.utils.parseEther("2.0") });
            await listener3.connect(owner).fund({ value: ethers.utils.parseEther("2.0") });
            await listener4.connect(owner).fund({ value: ethers.utils.parseEther("2.0") });

        });

        it("Should revert the whole operation without lazy calls", async function () {
            /// The lazy status is false by default

            const receiverAddress = await receiver.getAddress();

            expect(await ethers.provider.getBalance(receiverAddress)).to.equal(ethers.utils.parseEther("10009.0"));
            
            const tx = emitter.testBroadcastPayable(iris.address, "purchaseMade", receiverAddress, ethers.utils.parseEther("1.0"));

            await expect(tx).to.be.revertedWithCustomError(listener4, "TransferError").withArgs(receiverAddress, ethers.utils.parseEther("1.0"));
            
            /// The whole chain was reverted
            expect(await ethers.provider.getBalance(receiverAddress)).to.equal(ethers.utils.parseEther("10009.0"));
        });

        it("should still run with errors on listeners using lazy calls", async function () {
            const receiverAddress = await receiver.getAddress();

            expect(await ethers.provider.getBalance(receiverAddress)).to.equal(ethers.utils.parseEther("10009.0"));

            /// setting the lazy calls to true on the channel
            await iris.connect(owner).setChannelLazyStatus(emitter.address, true);

            const tx = await emitter.testBroadcastPayable(iris.address, "purchaseMade", receiverAddress, ethers.utils.parseEther("1.0"));

            /// the whole call worked ignoring listener4 errors
            expect(await ethers.provider.getBalance(receiverAddress)).to.equal(ethers.utils.parseEther("10012.0"));
        });
    });
    
    
});
