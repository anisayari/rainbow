//
//  GameStartView.swift
//  rainbow
//
//  Created by David Okun IBM on 5/13/18.
//  Copyright © 2018 IBM. All rights reserved.
//

import Foundation
import UIKit

class GameStartView: UIView {
    //swiftlint:disable weak_delegate
    weak var delegate: GameStartViewDelegate?
    
    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        configure()
    }
    
    private lazy var gameStartButton: UIButton = {
        let button = UIButton(frame: CGRect(x: 0, y: 0, width: 200, height: 200))
        button.layer.cornerRadius = 100
        button.setTitle("Play Now", for: .normal)
        button.setTitleColor(UIColor.white, for: .normal)
        button.layer.borderColor = UIColor.RainbowColors.pale.cgColor
        button.layer.borderWidth = 8.0
        button.titleLabel?.font = UIFont.RainbowFonts.bold(size: 28)
        button.titleLabel?.numberOfLines = 2
        button.titleLabel?.textAlignment = .center
        button.backgroundColor = UIColor.RainbowColors.orange
        button.addTarget(self, action: #selector(self.buttonTapped), for: .touchUpInside)
        return button
    }()
    
    @objc func buttonTapped() {
        delegate?.gameStartViewButtonTapped(passedView: self)
    }
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }
    
    private func configure() {
        backgroundColor = .white
        addSubview(gameStartButton)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gameStartButton.center = CGPoint(x: bounds.midX, y: bounds.midY)
    }
}
