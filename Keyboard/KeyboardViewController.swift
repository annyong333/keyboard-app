import UIKit

/// Milestone 1: a plain QWERTY keyboard that types letters.
/// Hit-zone learning (Milestone 2) will replace the simple button hit testing.
final class KeyboardViewController: UIInputViewController {

    private let rows: [[String]] = [
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l"],
        ["z", "x", "c", "v", "b", "n", "m"],
    ]

    private var isShifted = false
    private var letterButtons: [UIButton] = []
    private var shiftButton: UIButton!

    override func viewDidLoad() {
        super.viewDidLoad()
        buildKeyboard()
    }

    // MARK: - Layout

    private func buildKeyboard() {
        let container = UIStackView()
        container.axis = .vertical
        container.spacing = 10
        container.distribution = .fillEqually
        container.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(container)

        NSLayoutConstraint.activate([
            container.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 3),
            container.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -3),
            container.topAnchor.constraint(equalTo: view.topAnchor, constant: 8),
            container.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -4),
        ])
        let height = view.heightAnchor.constraint(equalToConstant: 216)
        height.priority = .defaultHigh
        height.isActive = true

        // Letter rows
        for (index, row) in rows.enumerated() {
            var keys: [UIButton] = row.map { makeLetterKey($0) }
            if index == 2 {
                shiftButton = makeKey(title: "⇧", action: #selector(shiftTapped))
                let delete = makeKey(title: "⌫", action: #selector(deleteTapped))
                keys = [shiftButton] + keys + [delete]
            }
            container.addArrangedSubview(makeRow(keys, inset: index == 1 ? 16 : 0))
        }

        // Bottom row: globe (if needed), space, return
        var bottom: [UIButton] = []
        if needsInputModeSwitchKey {
            let globe = makeKey(title: "🌐", action: nil)
            globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
            bottom.append(globe)
        }
        let space = makeKey(title: "space", action: #selector(spaceTapped))
        let ret = makeKey(title: "return", action: #selector(returnTapped))
        bottom += [space, ret]
        let bottomRow = UIStackView(arrangedSubviews: bottom)
        bottomRow.spacing = 6
        bottomRow.distribution = .fill
        space.setContentHuggingPriority(.defaultLow, for: .horizontal)
        for key in bottom where key !== space {
            key.widthAnchor.constraint(equalToConstant: key === ret ? 88 : 44).isActive = true
        }
        container.addArrangedSubview(bottomRow)
    }

    private func makeRow(_ keys: [UIButton], inset: CGFloat) -> UIView {
        let row = UIStackView(arrangedSubviews: keys)
        row.spacing = 6
        row.distribution = .fillEqually
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 0, left: inset, bottom: 0, right: inset)
        return row
    }

    private func makeLetterKey(_ letter: String) -> UIButton {
        let button = makeKey(title: letter, action: #selector(letterTapped(_:)))
        letterButtons.append(button)
        return button
    }

    private func makeKey(title: String, action: Selector?) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 20)
        button.setTitleColor(.label, for: .normal)
        button.backgroundColor = .secondarySystemBackground
        button.layer.cornerRadius = 5
        if let action {
            button.addTarget(self, action: action, for: .touchUpInside)
        }
        return button
    }

    // MARK: - Actions

    @objc private func letterTapped(_ sender: UIButton) {
        guard let letter = sender.currentTitle else { return }
        textDocumentProxy.insertText(letter)
        if isShifted { setShift(false) }
    }

    @objc private func shiftTapped() { setShift(!isShifted) }
    @objc private func deleteTapped() { textDocumentProxy.deleteBackward() }
    @objc private func spaceTapped() { textDocumentProxy.insertText(" ") }
    @objc private func returnTapped() { textDocumentProxy.insertText("\n") }

    private func setShift(_ on: Bool) {
        isShifted = on
        shiftButton.backgroundColor = on ? .systemGray3 : .secondarySystemBackground
        for button in letterButtons {
            guard let title = button.currentTitle else { continue }
            button.setTitle(on ? title.uppercased() : title.lowercased(), for: .normal)
        }
    }
}
